import SwiftUI
import UIKit
import Combine
import ArmoryCore

/// 全局状态管理中枢（桥接 ArmoryCore 存储、天气、定位、智能出装与 UI）
@MainActor
final class AppViewModel: ObservableObject {
    @Published var items: [GearItem] = []
    @Published var savedLoadouts: [SavedLoadout] = []
    @Published var weather: WeatherSnapshot = WeatherSnapshot.demo()
    @Published var isLoadingWeather = false
    @Published var weatherError: String?

    // 智能出装工作台状态
    @Published var selectedScene: OutfitScene = .commute
    @Published var preferredStyle: GearStyle? = nil
    @Published var lockedSlots: [GearSlot: UUID] = [:]
    @Published var manualOverrides: [GearSlot: UUID] = [:]
    @Published var unequippedSlots: Set<GearSlot> = []
    @Published var excludeNeedsWash: Bool = false
    @Published var includeAccessories: Bool = true
    @Published var recommendSeed: Int = 0
    @Published var recommendations: [OutfitRecommendation] = []
    @Published var selectedRecommendationIndex: Int = 0
    @Published var activeBannerMessage: String?

    // 3D 角色体型与 AI 试穿状态
    @Published var characterProfile: CharacterProfile = CharacterProfile()
    @Published var useAITryOnDisplay: Bool = false
    @Published var aiTryOnImage: UIImage?
    @Published var isGeneratingTryOn: Bool = false
    @Published var tryOnError: String?

    private static let profileDefaultsKey = "character.profile.v1"

    let store: ArmoryStore
    let weatherService = WeatherService()
    let locationManager = LocationManager()
    let authManager = AppleAuthManager()
    let subscriptionManager = SubscriptionManager()
    let syncManager = iCloudSyncManager()
    private var cancellables: Set<AnyCancellable> = []

    init(store: ArmoryStore = ArmoryStore(fileURL: ArmoryStore.defaultFileURL())) {
        self.store = store
        let snapshot = store.load(seedDemoIfMissing: false)
        self.items = snapshot.items
        self.savedLoadouts = snapshot.savedLoadouts
        if let cached = snapshot.lastWeather {
            self.weather = cached
        }
        if let profileData = UserDefaults.standard.data(forKey: Self.profileDefaultsKey),
           let decoded = try? JSONDecoder().decode(CharacterProfile.self, from: profileData) {
            self.characterProfile = decoded
        }
        authManager.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        recomputeRecommendations()
        refreshCachedTryOnImage()
    }

    var summary: ArmorySummary {
        ArmoryStore.computeSummary(items: items)
    }

    var currentRecommendation: OutfitRecommendation? {
        guard !recommendations.isEmpty else { return nil }
        let idx = min(selectedRecommendationIndex, recommendations.count - 1)
        let base = recommendations[idx]
        if manualOverrides.isEmpty && unequippedSlots.isEmpty {
            return base
        }
        var merged = base.itemIDsBySlot
        for (slot, id) in manualOverrides {
            merged[slot] = id
        }
        for slot in unequippedSlots {
            merged.removeValue(forKey: slot)
        }
        let chosenItems = merged.values.compactMap { item(for: $0) }
        return OutfitRecommender.evaluateSelection(
            items: chosenItems,
            weather: weather,
            scene: selectedScene,
            preferredStyle: preferredStyle
        )
    }

    /// 当前角色各槽位已穿戴的装备映射（用于驱动 3D 人偶与左右 8 槽位）
    var equippedBySlot: [GearSlot: GearItem] {
        guard let rec = currentRecommendation else { return [:] }
        var map: [GearSlot: GearItem] = [:]
        for (slot, id) in rec.itemIDsBySlot {
            if let gear = item(for: id) {
                map[slot] = gear
            }
        }
        return map
    }

    /// 当前套装综合六维 RPG 属性（保暖叠穿加成、防水防风以外壳/鞋履为主、其余取加权平均）
    var outfitAggregateStats: GearStats {
        let worn = Array(equippedBySlot.values)
        guard !worn.isEmpty else {
            return GearStats(warmth: 0, waterproof: 0, windproof: 0, breathability: 0, mobility: 0, versatility: 0)
        }
        let warmthSorted = worn.map { $0.stats.warmth }.sorted(by: >)
        let warmthPrimary = warmthSorted.first ?? 0
        let warmthBonus = warmthSorted.dropFirst().prefix(3).reduce(0) { $0 + Int(Double($1) * 0.28) }
        let warmth = min(100, warmthPrimary + warmthBonus)

        let outerWaterproof = equippedBySlot[.shell]?.stats.waterproof
            ?? equippedBySlot[.mid]?.stats.waterproof
            ?? worn.map(\.stats.waterproof).max()
            ?? 0
        let shoeWaterproof = equippedBySlot[.footwear]?.stats.waterproof ?? outerWaterproof
        let waterproof = min(100, Int((Double(outerWaterproof) * 0.72 + Double(shoeWaterproof) * 0.28).rounded()))

        let outerWindproof = equippedBySlot[.shell]?.stats.windproof
            ?? equippedBySlot[.mid]?.stats.windproof
            ?? worn.map(\.stats.windproof).max()
            ?? 0
        let bottomWindproof = equippedBySlot[.bottom]?.stats.windproof ?? outerWindproof
        let windproof = min(100, Int((Double(outerWindproof) * 0.75 + Double(bottomWindproof) * 0.25).rounded()))

        let avgBreath = worn.map(\.stats.breathability).reduce(0, +) / worn.count
        let avgMob = worn.map(\.stats.mobility).reduce(0, +) / worn.count
        let avgVers = worn.map(\.stats.versatility).reduce(0, +) / worn.count

        return GearStats(
            warmth: warmth,
            waterproof: waterproof,
            windproof: windproof,
            breathability: avgBreath,
            mobility: avgMob,
            versatility: avgVers
        )
    }

    func updateCharacterProfile(_ profile: CharacterProfile) {
        characterProfile = profile
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: Self.profileDefaultsKey)
        }
        refreshCachedTryOnImage()
        showToast("已应用体型：\(profile.compactSpecText)")
    }

    func refreshCachedTryOnImage() {
        let key = AITryOnService.cacheKey(profile: characterProfile, items: Array(equippedBySlot.values))
        aiTryOnImage = ImageStorage.loadTryOn(key: key)
        if aiTryOnImage == nil {
            useAITryOnDisplay = false
        }
    }

    func generateAITryOn() async {
        let worn = Array(equippedBySlot.values)
        guard !worn.isEmpty else {
            tryOnError = "请先为角色穿戴至少一件装备再生成 AI 试穿图。"
            return
        }
        let config = AISettingsStore.load()
        isGeneratingTryOn = true
        tryOnError = nil
        defer { isGeneratingTryOn = false }

        let refs: [AITryOnService.ReferenceImage] = worn
            .sorted { $0.slot.sortOrder < $1.slot.sortOrder }
            .compactMap { gear in
                guard let data = ImageStorage.jpegData(for: gear) else { return nil }
                return AITryOnService.ReferenceImage(label: "\(gear.slot.displayName) \(gear.displayTitle)", jpegData: data)
            }

        do {
            let imageData = try await AITryOnService.generateTryOnImage(
                profile: characterProfile,
                equippedItems: worn,
                referenceImages: refs,
                config: config
            )
            let key = AITryOnService.cacheKey(profile: characterProfile, items: worn)
            if let saved = ImageStorage.saveTryOn(imageData, key: key) {
                aiTryOnImage = saved
                useAITryOnDisplay = true
                showToast("AI 定妆照已生成")
            } else {
                tryOnError = "AI 返回的图片数据无法解析，请稍后重试。"
            }
        } catch {
            tryOnError = error.localizedDescription
        }
    }

    func item(for id: UUID) -> GearItem? {
        items.first { $0.id == id }
    }

    func persist(triggerCloudSync: Bool = true) {
        let snapshot = ArmorySnapshot(
            items: items,
            savedLoadouts: savedLoadouts,
            lastWeather: weather
        )
        try? store.save(snapshot)
        if triggerCloudSync && subscriptionManager.isProUnlocked && syncManager.isSyncEnabled {
            Task { await triggerICloudSync(silent: true) }
        }
    }

    func triggerICloudSync(silent: Bool = false) async {
        guard subscriptionManager.isProUnlocked else {
            if !silent { showToast("iCloud 云同步为 Pro 专属功能") }
            return
        }
        let localSnapshot = ArmorySnapshot(
            items: items,
            savedLoadouts: savedLoadouts,
            lastWeather: weather
        )
        await syncManager.syncNow(localSnapshot: localSnapshot) { merged in
            self.items = merged.items
            self.savedLoadouts = merged.savedLoadouts
            self.persist(triggerCloudSync: false)
            self.recomputeRecommendations()
        }
        if !silent {
            if case .synced = syncManager.state {
                showToast("iCloud 同步完成")
            }
        }
    }

    func showToast(_ message: String) {
        activeBannerMessage = message
        Task {
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if self.activeBannerMessage == message {
                self.activeBannerMessage = nil
            }
        }
    }

    // MARK: - 装备 CRUD

    func addGear(_ item: GearItem) {
        items.insert(item, at: 0)
        persist()
        recomputeRecommendations()
        showToast("已入库：\(item.name)")
    }

    func updateGear(_ item: GearItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx] = item
        persist()
        recomputeRecommendations()
    }

    func deleteGear(_ item: GearItem) {
        ImageStorage.delete(fileName: item.imageFileName)
        items.removeAll { $0.id == item.id }
        lockedSlots = lockedSlots.filter { $0.value != item.id }
        manualOverrides = manualOverrides.filter { $0.value != item.id }
        persist()
        recomputeRecommendations()
        showToast("已移除：\(item.name)")
    }

    func clearAllData() {
        for item in items {
            ImageStorage.delete(fileName: item.imageFileName)
        }
        items = []
        savedLoadouts = []
        lockedSlots = [:]
        manualOverrides = [:]
        unequippedSlots = []
        recommendations = []
        selectedRecommendationIndex = 0
        aiTryOnImage = nil
        useAITryOnDisplay = false
        persist()
        showToast("已清空全部装备数据")
    }

    // MARK: - 穿着 / 养护

    func recordSingleWear(itemID: UUID, scene: OutfitScene? = nil, note: String = "") {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        _ = DurabilityEngine.recordWear(
            on: &items[idx],
            scene: scene ?? selectedScene,
            weather: weather,
            note: note
        )
        let name = items[idx].name
        persist()
        recomputeRecommendations()
        showToast("已穿戴：\(name)")
    }

    func performMaintenance(itemID: UUID, action: MaintenanceAction, cost: Double = 0, note: String = "") {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        _ = DurabilityEngine.applyMaintenance(on: &items[idx], action: action, cost: cost, note: note)
        let name = items[idx].name
        persist()
        recomputeRecommendations()
        showToast("\(action.displayName)：\(name)")
    }

    func resetWearLogs(itemID: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        DurabilityEngine.resetWearHistory(on: &items[idx])
        let name = items[idx].name
        persist()
        recomputeRecommendations()
        showToast("已重置穿着记录：\(name)")
    }

    func resetWashLogs(itemID: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        DurabilityEngine.resetWashHistory(on: &items[idx])
        let name = items[idx].name
        persist()
        recomputeRecommendations()
        showToast("已重置清洗记录：\(name)")
    }

    func resetAllRecords(itemID: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == itemID }) else { return }
        DurabilityEngine.resetAllRecords(on: &items[idx])
        let name = items[idx].name
        persist()
        recomputeRecommendations()
        showToast("已重置全部记录与耐久：\(name)")
    }

    func equipCurrentLoadout() {
        guard let rec = currentRecommendation else { return }
        var equippedCount = 0
        for id in rec.itemIDsBySlot.values {
            if let idx = items.firstIndex(where: { $0.id == id }) {
                _ = DurabilityEngine.recordWear(
                    on: &items[idx],
                    scene: selectedScene,
                    weather: weather,
                    note: "一键出装：\(rec.harmony.paletteLabel)"
                )
                equippedCount += 1
            }
        }
        persist()
        recomputeRecommendations()
        showToast("已装备整套 \(equippedCount) 件装备，耐久已结算")
    }

    func saveCurrentLoadout(name: String) {
        guard let rec = currentRecommendation else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let loadout = SavedLoadout(
            name: trimmed.isEmpty ? rec.harmony.paletteLabel : trimmed,
            scene: selectedScene,
            itemIDsBySlot: rec.itemIDsBySlot,
            weatherCity: weather.cityName,
            weatherTempC: weather.apparentTempC,
            weatherCondition: weather.condition,
            harmonyLabel: rec.harmony.paletteLabel,
            score: rec.breakdown.totalScore
        )
        savedLoadouts.insert(loadout, at: 0)
        persist()
        showToast("已收藏套装：\(loadout.name)")
    }

    func equipSavedLoadout(_ loadout: SavedLoadout) {
        guard let idx = savedLoadouts.firstIndex(where: { $0.id == loadout.id }) else { return }
        savedLoadouts[idx].timesEquipped += 1
        savedLoadouts[idx].lastEquippedDate = Date()

        var equippedCount = 0
        for id in loadout.itemIDsBySlot.values {
            if let itemIdx = items.firstIndex(where: { $0.id == id }) {
                _ = DurabilityEngine.recordWear(
                    on: &items[itemIdx],
                    scene: loadout.scene,
                    weather: weather,
                    note: "套装：\(loadout.name)"
                )
                equippedCount += 1
            }
        }
        persist()
        recomputeRecommendations()
        showToast("已穿上「\(loadout.name)」(\(equippedCount)件)")
    }

    func deleteSavedLoadout(_ loadout: SavedLoadout) {
        savedLoadouts.removeAll { $0.id == loadout.id }
        persist()
    }

    // MARK: - 智能配装操作

    func recomputeRecommendations() {
        let req = OutfitRecommender.Request(
            weather: weather,
            scene: selectedScene,
            lockedSlots: lockedSlots,
            preferredStyle: preferredStyle,
            includeAccessories: includeAccessories,
            excludeNeedsWash: excludeNeedsWash,
            seed: recommendSeed
        )
        recommendations = OutfitRecommender.recommend(inventory: items, request: req, count: 3)
        if selectedRecommendationIndex >= recommendations.count {
            selectedRecommendationIndex = 0
        }
        refreshCachedTryOnImage()
    }

    func rerollLoadout() {
        recommendSeed += 1
        manualOverrides = [:]
        unequippedSlots = []
        recomputeRecommendations()
        refreshCachedTryOnImage()
    }

    func smartMatchLoadout() {
        recommendSeed = 0
        manualOverrides = [:]
        unequippedSlots = []
        lockedSlots = [:]
        recomputeRecommendations()
        refreshCachedTryOnImage()
        showToast("已按当前天气重新智能出装")
    }

    func toggleLock(slot: GearSlot, itemID: UUID) {
        if lockedSlots[slot] == itemID {
            lockedSlots.removeValue(forKey: slot)
        } else {
            lockedSlots[slot] = itemID
        }
        recomputeRecommendations()
    }

    func overrideSlot(_ slot: GearSlot, with itemID: UUID) {
        unequippedSlots.remove(slot)
        manualOverrides[slot] = itemID
        lockedSlots[slot] = itemID
        refreshCachedTryOnImage()
    }

    func unequipSlot(_ slot: GearSlot) {
        manualOverrides.removeValue(forKey: slot)
        lockedSlots.removeValue(forKey: slot)
        unequippedSlots.insert(slot)
        refreshCachedTryOnImage()
    }

    // MARK: - 天气与定位

    func refreshWeatherByGPS() async {
        isLoadingWeather = true
        weatherError = nil
        defer { isLoadingWeather = false }
        do {
            let (coord, cityName) = try await locationManager.requestCurrentCity()
            let fresh = try await weatherService.fetchWeather(
                latitude: coord.latitude,
                longitude: coord.longitude,
                cityName: cityName
            )
            weather = fresh
            persist()
            recomputeRecommendations()
            showToast("已更新 \(cityName) 实时天气")
        } catch {
            weatherError = error.localizedDescription
        }
    }

    func refreshWeather(for city: CitySearchResult) async {
        isLoadingWeather = true
        weatherError = nil
        defer { isLoadingWeather = false }
        do {
            let fresh = try await weatherService.fetchWeather(
                latitude: city.latitude,
                longitude: city.longitude,
                cityName: city.name
            )
            weather = fresh
            persist()
            recomputeRecommendations()
            showToast("已切换至 \(city.name)")
        } catch {
            weatherError = "获取 \(city.name) 天气失败：\(error.localizedDescription)"
        }
    }
}
