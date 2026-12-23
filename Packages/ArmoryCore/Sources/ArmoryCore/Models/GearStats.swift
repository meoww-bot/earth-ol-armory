import Foundation

/// 六维核心 RPG 装备属性（0~100）
public struct GearStats: Codable, Equatable, Hashable, Sendable {
    public var warmth: Int        // 保暖 / 抗寒
    public var waterproof: Int    // 防水 / 抗雨
    public var windproof: Int     // 防风 / 抗风
    public var breathability: Int // 透气 / 散热
    public var mobility: Int      // 机动 / 舒适灵活
    public var versatility: Int   // 百搭 / 颜值跨场景

    public init(
        warmth: Int = 40,
        waterproof: Int = 15,
        windproof: Int = 35,
        breathability: Int = 65,
        mobility: Int = 70,
        versatility: Int = 70
    ) {
        self.warmth = Self.clamp(warmth)
        self.waterproof = Self.clamp(waterproof)
        self.windproof = Self.clamp(windproof)
        self.breathability = Self.clamp(breathability)
        self.mobility = Self.clamp(mobility)
        self.versatility = Self.clamp(versatility)
    }

    public static func clamp(_ value: Int) -> Int {
        min(100, max(0, value))
    }

    /// 雷达图按顺序返回六个维度与值
    public var dimensions: [(label: String, shortLabel: String, value: Int, hexColor: String)] {
        [
            ("保暖", "暖", warmth, "#F97316"),
            ("防水", "水", waterproof, "#38BDF8"),
            ("防风", "风", windproof, "#22D3EE"),
            ("透气", "透", breathability, "#34D399"),
            ("机动", "动", mobility, "#A78BFA"),
            ("百搭", "搭", versatility, "#FBBF24")
        ]
    }

    /// 六维综合基础战力（0~100）
    public var compositeScore: Double {
        let weighted =
            Double(warmth) * 0.16 +
            Double(waterproof) * 0.18 +
            Double(windproof) * 0.16 +
            Double(breathability) * 0.16 +
            Double(mobility) * 0.17 +
            Double(versatility) * 0.17
        return min(100, max(0, weighted))
    }

    /// 归一化六维数组（用于绘制雷达图）
    public var normalizedValues: [Double] {
        [warmth, waterproof, windproof, breathability, mobility, versatility].map { Double($0) / 100.0 }
    }
}

/// 装备温度适用区间（摄氏度）
public struct TempRange: Codable, Equatable, Hashable, Sendable {
    public var minC: Double       // 舒适下限
    public var maxC: Double       // 舒适上限
    public var extremeMinC: Double // 叠穿极限下限

    public init(minC: Double, maxC: Double, extremeMinC: Double? = nil) {
        let lo = min(minC, maxC)
        let hi = max(minC, maxC)
        self.minC = lo
        self.maxC = hi
        self.extremeMinC = min(extremeMinC ?? (lo - 6.0), lo)
    }

    public var midpointC: Double {
        (minC + maxC) / 2.0
    }

    public var displayText: String {
        "\(Int(minC.rounded()))°C ~ \(Int(maxC.rounded()))°C"
    }

    /// 某温度相对于该装备单穿舒适区间的偏离度（0 表示正合适，负值表示太冷，正值表示太热）
    public func signedDelta(from tempC: Double) -> Double {
        if tempC < minC {
            return tempC - minC
        } else if tempC > maxC {
            return tempC - maxC
        }
        return 0
    }

    public func contains(_ tempC: Double) -> Bool {
        tempC >= minC && tempC <= maxC
    }
}
