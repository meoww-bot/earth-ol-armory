import Foundation

/// 持久化数据结构快照
public struct ArmorySnapshot: Codable, Equatable, Sendable {
    public var items: [GearItem]
    public var savedLoadouts: [SavedLoadout]
    public var lastWeather: WeatherSnapshot?
    public var customCityQuery: String?

    public init(
        items: [GearItem] = [],
        savedLoadouts: [SavedLoadout] = [],
        lastWeather: WeatherSnapshot? = nil,
        customCityQuery: String? = nil
    ) {
        self.items = items
        self.savedLoadouts = savedLoadouts
        self.lastWeather = lastWeather
        self.customCityQuery = customCityQuery
    }
}

/// 装备库总览统计
public struct ArmorySummary: Equatable, Sendable {
    public let totalItems: Int
    public let activeItems: Int
    public let totalValueCNY: Double
    public let totalWearCount: Int
    public let averageCPWCNY: Double
    public let averageOwnedDays: Int
    public let averageDurability: Double
    public let totalPowerScore: Int
    public let needsWashCount: Int
    public let lowDurabilityCount: Int
    public let rarityCounts: [GearRarity: Int]
    public let slotCounts: [GearSlot: Int]
    public let colorFamilyCounts: [ColorFamily: Int]
    public let bestValueItem: GearItem?
    public let longestOwnedItem: GearItem?
    public let highestPowerItem: GearItem?
}

/// JSON 原子写入本地仓库（iOS/macOS/Unit Tests 通用）
public final class ArmoryStore {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) {
        self.fileURL = fileURL
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("EarthOLArmory", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("armory-data.json")
    }

    public func load(seedDemoIfMissing: Bool = false) -> ArmorySnapshot {
        if FileManager.default.fileExists(atPath: fileURL.path),
           let data = try? Data(contentsOf: fileURL),
           let snapshot = try? decoder.decode(ArmorySnapshot.self, from: data) {
            return snapshot
        }
        if seedDemoIfMissing {
            let demo = ArmorySnapshot(
                items: DemoData.starterInventory(),
                savedLoadouts: [],
                lastWeather: WeatherSnapshot.demo()
            )
            try? save(demo)
            return demo
        }
        return ArmorySnapshot()
    }

    public func save(_ snapshot: ArmorySnapshot) throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try encoder.encode(snapshot)
        try data.write(to: fileURL, options: [.atomic])
    }

    /// 计算装备库综合统计面板数据
    public static func computeSummary(items: [GearItem]) -> ArmorySummary {
        let active = items.filter { $0.status != .retired }
        let totalValue = items.reduce(0.0) { $0 + $1.totalInvestedCNY }
        let totalWears = items.reduce(0) { $0 + $1.wearCount }
        let avgCPW = totalWears > 0 ? totalValue / Double(totalWears) : totalValue
        let avgDur = active.isEmpty ? 0 : active.reduce(0.0) { $0 + $1.durabilityPercentage } / Double(active.count)
        let totalPower = active.reduce(0) { $0 + $1.powerScore }

        var rarityCounts: [GearRarity: Int] = [:]
        var slotCounts: [GearSlot: Int] = [:]
        var colorCounts: [ColorFamily: Int] = [:]
        for item in active {
            rarityCounts[item.rarity, default: 0] += 1
            slotCounts[item.slot, default: 0] += 1
            colorCounts[item.primaryColor.family, default: 0] += 1
        }

        let bestValue = items.filter { $0.wearCount > 0 }.min { $0.costPerWearCNY < $1.costPerWearCNY }
        let longestOwned = active.max { $0.ownedDays < $1.ownedDays }
        let highestPower = active.max { $0.powerScore < $1.powerScore }
        let avgOwned = active.isEmpty ? 0 : active.reduce(0) { $0 + $1.ownedDays } / active.count

        return ArmorySummary(
            totalItems: items.count,
            activeItems: active.count,
            totalValueCNY: totalValue,
            totalWearCount: totalWears,
            averageCPWCNY: avgCPW,
            averageOwnedDays: avgOwned,
            averageDurability: avgDur,
            totalPowerScore: totalPower,
            needsWashCount: active.filter(\.needsWash).count,
            lowDurabilityCount: active.filter(\.needsRepairWarning).count,
            rarityCounts: rarityCounts,
            slotCounts: slotCounts,
            colorFamilyCounts: colorCounts,
            bestValueItem: bestValue,
            longestOwnedItem: longestOwned,
            highestPowerItem: highestPower
        )
    }
}
