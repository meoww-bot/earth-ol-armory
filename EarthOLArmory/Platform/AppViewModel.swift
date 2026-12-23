import SwiftUI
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
    @Published var excludeNeedsWash: Bool = false
    @Published var includeAccessories: Bool = true
    @Published var recommendSeed: Int = 0
    @Published var recommendations: [OutfitRecommendation] = []
    @Published var selectedRecommendationIndex: Int = 0
    @Published var activeBannerMessage: String?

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
        authManager.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        recomputeRecommendations()
    }

    var summary: ArmorySummary {
        ArmoryStore.computeSummary(items: items)
    }

    var currentRecommendation: OutfitRecommendation? {
        guard !recommendations.isEmpty else { return nil }
        let idx = min(selectedRecommendationIndex, recommendations.count - 1)
        let base = recommendations[idx]
        if manualOverrides.isEmpty {
            return base
        }
        var merged = base.itemIDsBySlot
        for (slot, id) in manualOverrides {
            merged[slot] = id
        }
        let chosenItems = merged.values.compactMap { item(for: $0) }
        return OutfitRecommender.evaluateSelection(
            items: chosenItems,
            weather: weather,
            scene: selectedScene,
            preferredStyle: preferredStyle
        )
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
        recommendations = []
        selectedRecommendationIndex = 0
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
    }

    func rerollLoadout() {
        recommendSeed += 1
        manualOverrides = [:]
        recomputeRecommendations()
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
        manualOverrides[slot] = itemID
        lockedSlots[slot] = itemID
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
