import Foundation

/// 配色分析结果
public struct ColorHarmonyResult: Codable, Equatable, Sendable {
    public var score: Double            // 0~100
    public var paletteLabel: String     // 如 "山系大地色", "曜石极简", "撞色点睛"
    public var ruleName: String         // 如 "60-30-10 中性锚定", "同色系渐变", "邻近色和谐"
    public var summary: String
    public var warnings: [String]
    public var swatches: [GearColor]

    public init(
        score: Double,
        paletteLabel: String,
        ruleName: String,
        summary: String,
        warnings: [String] = [],
        swatches: [GearColor] = []
    ) {
        self.score = min(100, max(0, score))
        self.paletteLabel = paletteLabel
        self.ruleName = ruleName
        self.summary = summary
        self.warnings = warnings
        self.swatches = swatches
    }
}

/// 推荐评分拆解
public struct OutfitScoreBreakdown: Codable, Equatable, Sendable {
    public var totalScore: Double        // 0~100
    public var weatherMatch: Double      // 温度与天气防护匹配 (0~100)
    public var colorHarmony: Double      // 色彩协调度 (0~100)
    public var sceneFit: Double          // 场景/风格契合 (0~100)
    public var durabilityHealth: Double  // 耐久健康度 (0~100)
    public var estimatedTempMinC: Double
    public var estimatedTempMaxC: Double
    public var totalCLO: Double
    public var totalWeightGrams: Int
    public var totalPowerScore: Int
    public var totalValueCNY: Double

    public init(
        totalScore: Double,
        weatherMatch: Double,
        colorHarmony: Double,
        sceneFit: Double,
        durabilityHealth: Double,
        estimatedTempMinC: Double,
        estimatedTempMaxC: Double,
        totalCLO: Double,
        totalWeightGrams: Int,
        totalPowerScore: Int,
        totalValueCNY: Double
    ) {
        self.totalScore = totalScore
        self.weatherMatch = weatherMatch
        self.colorHarmony = colorHarmony
        self.sceneFit = sceneFit
        self.durabilityHealth = durabilityHealth
        self.estimatedTempMinC = estimatedTempMinC
        self.estimatedTempMaxC = estimatedTempMaxC
        self.totalCLO = totalCLO
        self.totalWeightGrams = totalWeightGrams
        self.totalPowerScore = totalPowerScore
        self.totalValueCNY = totalValueCNY
    }

    public var comfortRangeText: String {
        "\(Int(estimatedTempMinC.rounded()))°C ~ \(Int(estimatedTempMaxC.rounded()))°C"
    }
}

/// 智能推荐出装方案
public struct OutfitRecommendation: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var scene: OutfitScene
    public var itemIDsBySlot: [GearSlot: UUID]
    public var breakdown: OutfitScoreBreakdown
    public var harmony: ColorHarmonyResult
    public var reasons: [String]
    public var warnings: [String]
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        scene: OutfitScene,
        itemIDsBySlot: [GearSlot: UUID],
        breakdown: OutfitScoreBreakdown,
        harmony: ColorHarmonyResult,
        reasons: [String],
        warnings: [String],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.scene = scene
        self.itemIDsBySlot = itemIDsBySlot
        self.breakdown = breakdown
        self.harmony = harmony
        self.reasons = reasons
        self.warnings = warnings
        self.createdAt = createdAt
    }

    public var orderedSlots: [GearSlot] {
        itemIDsBySlot.keys.sorted { $0.sortOrder < $1.sortOrder }
    }
}

/// 保存的套装 / 今日出装记录
public struct SavedLoadout: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var scene: OutfitScene
    public var itemIDsBySlot: [GearSlot: UUID]
    public var weatherCity: String?
    public var weatherTempC: Double?
    public var weatherCondition: WeatherCondition?
    public var harmonyLabel: String
    public var score: Double
    public var note: String
    public var createdAt: Date
    public var lastEquippedDate: Date?
    public var timesEquipped: Int

    public init(
        id: UUID = UUID(),
        name: String,
        scene: OutfitScene,
        itemIDsBySlot: [GearSlot: UUID],
        weatherCity: String? = nil,
        weatherTempC: Double? = nil,
        weatherCondition: WeatherCondition? = nil,
        harmonyLabel: String = "",
        score: Double = 85,
        note: String = "",
        createdAt: Date = Date(),
        lastEquippedDate: Date? = nil,
        timesEquipped: Int = 0
    ) {
        self.id = id
        self.name = name
        self.scene = scene
        self.itemIDsBySlot = itemIDsBySlot
        self.weatherCity = weatherCity
        self.weatherTempC = weatherTempC
        self.weatherCondition = weatherCondition
        self.harmonyLabel = harmonyLabel
        self.score = score
        self.note = note
        self.createdAt = createdAt
        self.lastEquippedDate = lastEquippedDate
        self.timesEquipped = timesEquipped
    }
}
