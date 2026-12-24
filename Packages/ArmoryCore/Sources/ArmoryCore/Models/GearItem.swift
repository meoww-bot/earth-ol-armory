import Foundation

/// 单次穿着记录
public struct WearLogEntry: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var scene: OutfitScene
    public var temperatureC: Double?
    public var weatherCondition: WeatherCondition?
    public var durabilityDelta: Double
    public var note: String

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        scene: OutfitScene = .commute,
        temperatureC: Double? = nil,
        weatherCondition: WeatherCondition? = nil,
        durabilityDelta: Double = 0,
        note: String = ""
    ) {
        self.id = id
        self.date = date
        self.scene = scene
        self.temperatureC = temperatureC
        self.weatherCondition = weatherCondition
        self.durabilityDelta = durabilityDelta
        self.note = note
    }
}

/// 单次养护/维修记录
public struct MaintenanceLogEntry: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var action: MaintenanceAction
    public var durabilityRestored: Double
    public var cost: Double
    public var note: String

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        action: MaintenanceAction,
        durabilityRestored: Double = 0,
        cost: Double = 0,
        note: String = ""
    ) {
        self.id = id
        self.date = date
        self.action = action
        self.durabilityRestored = durabilityRestored
        self.cost = cost
        self.note = note
    }
}

/// 核心装备实体
public struct GearItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var brand: String
    public var modelCode: String
    public var slot: GearSlot
    public var rarity: GearRarity
    public var status: GearStatus

    // 外观与色彩
    public var primaryColor: GearColor
    public var secondaryColor: GearColor?
    public var officialColors: [GearColor]?
    public var imageFileName: String?    // 本地保存的压缩图片文件名
    public var bundledImageName: String? // App 内置离线百科图片资源名
    public var remoteImageURL: String?   // 官网导入时的图片链接

    // RPG 核心属性与温区
    public var stats: GearStats
    public var tempRange: TempRange
    public var material: MaterialCategory
    public var fabricDetail: String     // 如 "N40p-X 3L GORE-TEX"
    public var weightGrams: Int?
    public var size: String
    public var perks: [GearPerk]
    public var styles: [GearStyle]
    public var scenes: [OutfitScene]
    public var seasons: [Season]

    // 耐久与养护
    public var durability: Double
    public var maxDurability: Double
    public var wearCount: Int
    public var wearsSinceWash: Int
    public var washIntervalWears: Int
    public var lastWornDate: Date?
    public var lastWashedDate: Date?

    // 购入与经济
    public var purchaseDate: Date
    public var purchasePrice: Double
    public var retailPrice: Double?
    public var currency: CurrencyCode
    public var purchaseChannel: String
    public var targetCostPerWear: Double

    // 元信息
    public var sourceURL: String?
    public var storageLocation: String
    public var notes: String
    public var wearLogs: [WearLogEntry]
    public var maintenanceLogs: [MaintenanceLogEntry]
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        brand: String = "",
        modelCode: String = "",
        slot: GearSlot,
        rarity: GearRarity = .common,
        status: GearStatus = .ready,
        primaryColor: GearColor = GearColor(name: "曜石黑", hex: "#1C1E22"),
        secondaryColor: GearColor? = nil,
        officialColors: [GearColor]? = nil,
        imageFileName: String? = nil,
        bundledImageName: String? = nil,
        remoteImageURL: String? = nil,
        stats: GearStats = GearStats(),
        tempRange: TempRange = TempRange(minC: 10, maxC: 22),
        material: MaterialCategory = .cotton,
        fabricDetail: String = "",
        weightGrams: Int? = nil,
        size: String = "M",
        perks: [GearPerk] = [],
        styles: [GearStyle] = [.minimalist],
        scenes: [OutfitScene] = [.commute],
        seasons: [Season] = [.spring, .autumn],
        durability: Double = 100,
        maxDurability: Double = 100,
        wearCount: Int = 0,
        wearsSinceWash: Int = 0,
        washIntervalWears: Int? = nil,
        lastWornDate: Date? = nil,
        lastWashedDate: Date? = nil,
        purchaseDate: Date = Date(),
        purchasePrice: Double = 0,
        retailPrice: Double? = nil,
        currency: CurrencyCode = .CNY,
        purchaseChannel: String = "",
        targetCostPerWear: Double = 15,
        sourceURL: String? = nil,
        storageLocation: String = "主衣柜",
        notes: String = "",
        wearLogs: [WearLogEntry] = [],
        maintenanceLogs: [MaintenanceLogEntry] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.modelCode = modelCode
        self.slot = slot
        self.rarity = rarity
        self.status = status
        self.primaryColor = primaryColor
        self.secondaryColor = secondaryColor
        self.officialColors = officialColors
        self.imageFileName = imageFileName
        self.bundledImageName = bundledImageName
        self.remoteImageURL = remoteImageURL
        self.stats = stats
        self.tempRange = tempRange
        self.material = material
        self.fabricDetail = fabricDetail
        self.weightGrams = weightGrams
        self.size = size
        self.perks = perks
        self.styles = styles
        self.scenes = scenes
        self.seasons = seasons
        self.maxDurability = max(1, maxDurability)
        self.durability = min(self.maxDurability, max(0, durability))
        self.wearCount = max(0, wearCount)
        self.wearsSinceWash = max(0, wearsSinceWash)
        self.washIntervalWears = washIntervalWears ?? (slot.defaultWashInterval + perks.reduce(0) { $0 + $1.bonusWashInterval })
        self.lastWornDate = lastWornDate
        self.lastWashedDate = lastWashedDate
        self.purchaseDate = purchaseDate
        self.purchasePrice = max(0, purchasePrice)
        self.retailPrice = retailPrice
        self.currency = currency
        self.purchaseChannel = purchaseChannel
        self.targetCostPerWear = max(0.1, targetCostPerWear)
        self.sourceURL = sourceURL
        self.storageLocation = storageLocation
        self.notes = notes
        self.wearLogs = wearLogs
        self.maintenanceLogs = maintenanceLogs
        self.createdAt = createdAt
    }

    // MARK: - 计算属性

    public var durabilityPercentage: Double {
        guard maxDurability > 0 else { return 0 }
        return (durability / maxDurability) * 100.0
    }

    public var durabilityGrade: DurabilityGrade {
        DurabilityGrade.from(percentage: durabilityPercentage)
    }

    public var waterproofLevel: WaterproofLevel {
        WaterproofLevel.from(score: stats.waterproof)
    }

    /// 折合人民币实付价
    public var priceInCNY: Double {
        purchasePrice * currency.approxRateToCNY
    }

    /// 含维护成本的总投入（人民币）
    public var totalInvestedCNY: Double {
        priceInCNY + maintenanceLogs.reduce(0) { $0 + $1.cost }
    }

    /// 单次穿着成本（CPW，人民币）
    public var costPerWearCNY: Double {
        totalInvestedCNY / Double(max(1, wearCount))
    }

    /// 回本进度（0~1+，实付价 ÷ 目标 CPW 作为目标穿着次数）
    public var breakEvenProgress: Double {
        let targetWears = max(1.0, priceInCNY / targetCostPerWear)
        return min(1.0, Double(wearCount) / targetWears)
    }

    /// 距离购入已持有天数
    public var ownedDays: Int {
        max(1, Calendar.current.dateComponents([.day], from: purchaseDate, to: Date()).day ?? 1)
    }

    /// 友好的持续/持有时长文案（如 "18 天"、"9 个月"、"1 年 3 个月"）
    public var ownedDurationText: String {
        let days = ownedDays
        if days < 30 {
            return "\(days) 天"
        }
        let months = days / 30
        if months < 12 {
            return "\(months) 个月"
        }
        let years = months / 12
        let remMonths = months % 12
        return remMonths == 0 ? "\(years) 年" : "\(years) 年 \(remMonths) 个月"
    }

    /// 是否需要清洗提示
    public var needsWash: Bool {
        wearsSinceWash >= washIntervalWears && status.canEquip
    }

    /// 耐久是否偏低告警
    public var needsRepairWarning: Bool {
        durabilityPercentage < 40 && status != .retired
    }

    /// 装备综合战力（受稀有度、词条与当前耐久衰减影响）
    public var powerScore: Int {
        let durabilityFactor = 0.60 + 0.40 * (durabilityPercentage / 100.0)
        let perkBonus = min(18.0, Double(perks.count) * 2.5)
        let raw = (stats.compositeScore + perkBonus) * rarity.powerMultiplier * durabilityFactor
        return Int(raw.rounded())
    }

    /// 热阻值估算（CLO 单位，用于三层叠穿计算套装温区）
    public var estimatedCLO: Double {
        let baseCLO: Double
        switch slot {
        case .base:
            baseCLO = 0.14 + Double(stats.warmth) / 100.0 * 0.42
        case .mid:
            baseCLO = 0.25 + Double(stats.warmth) / 100.0 * 1.15
        case .shell:
            baseCLO = 0.18 + Double(stats.warmth) / 100.0 * 1.35 + Double(stats.windproof) / 100.0 * 0.18
        case .bottom:
            baseCLO = 0.18 + Double(stats.warmth) / 100.0 * 0.55
        case .footwear:
            baseCLO = 0.08 + Double(stats.warmth) / 100.0 * 0.22
        case .head:
            baseCLO = 0.05 + Double(stats.warmth) / 100.0 * 0.18
        case .accessory:
            baseCLO = 0.02 + Double(stats.warmth) / 100.0 * 0.14
        case .bag:
            baseCLO = 0.0
        }
        return baseCLO
    }

    public var displayTitle: String {
        brand.isEmpty ? name : "\(brand) \(name)"
    }
}
