import Foundation

/// 颜色家族归类（用于配色和谐度判定）
public enum ColorFamily: String, Codable, CaseIterable, Sendable {
    case neutralDark   // 黑、炭灰、深灰
    case neutralLight  // 白、米白、浅灰
    case earth         // 卡其、军绿、驼色、棕色、沙色
    case blue          // 藏青、丹宁蓝、钴蓝、天蓝
    case red           // 正红、酒红、砖红
    case orange        // 焦糖橙、铁锈橙、亮橙
    case yellow        // 芥末黄、姜黄、柠檬黄
    case green         // 森林绿、鼠尾草绿、荧光绿
    case purple        // 薰衣草紫、深紫
    case pink          // 灰粉、桃粉

    public var displayName: String {
        switch self {
        case .neutralDark: return "深中性色"
        case .neutralLight: return "浅中性色"
        case .earth: return "大地色"
        case .blue: return "蓝色系"
        case .red: return "红色系"
        case .orange: return "橙色系"
        case .yellow: return "黄色系"
        case .green: return "绿色系"
        case .purple: return "紫色系"
        case .pink: return "粉色系"
        }
    }

    public var isNeutral: Bool {
        self == .neutralDark || self == .neutralLight
    }
}

/// HSV 颜色分量（h: 0..<360, s: 0...1, v: 0...1）
public struct HSVColor: Equatable, Sendable {
    public let h: Double
    public let s: Double
    public let v: Double

    public init(h: Double, s: Double, v: Double) {
        self.h = h.truncatingRemainder(dividingBy: 360) < 0
            ? h.truncatingRemainder(dividingBy: 360) + 360
            : h.truncatingRemainder(dividingBy: 360)
        self.s = min(1, max(0, s))
        self.v = min(1, max(0, v))
    }

    public var isAchromatic: Bool {
        s < 0.14 || v < 0.16 || (v > 0.90 && s < 0.10)
    }

    public var isEarthTone: Bool {
        (h >= 18 && h <= 65 && s >= 0.12 && s <= 0.58 && v >= 0.22 && v <= 0.85) ||
        (h >= 66 && h <= 125 && s >= 0.12 && s <= 0.45 && v >= 0.20 && v <= 0.58)
    }

    public var family: ColorFamily {
        // 极低明度（如始祖鸟官方 Black #090E0D，v=0.055）即便 RGB 微差导致饱和度偏高，肉眼仍属于纯黑深中性色
        if v < 0.16 {
            return .neutralDark
        }
        if v < 0.36 && s < 0.25 {
            return .neutralDark
        }
        if v >= 0.72 && s < 0.14 {
            return .neutralLight
        }
        if s < 0.14 {
            return v < 0.55 ? .neutralDark : .neutralLight
        }
        if isEarthTone {
            return .earth
        }
        switch h {
        case 0..<15, 340...360:
            return s < 0.45 && v > 0.65 ? .pink : .red
        case 15..<42:
            return .orange
        case 42..<68:
            return .yellow
        case 68..<170:
            return .green
        case 170..<255:
            return .blue
        case 255..<305:
            return .purple
        default:
            return .pink
        }
    }
}

/// 装备色彩定义（支持内置离线配色图与历史色标注）
public struct GearColor: Codable, Equatable, Hashable, Identifiable, Sendable {
    public var id: String { "\(name)-\(hex.uppercased())" }
    public var name: String
    public var hex: String
    public var imageURL: String?
    public var bundledImageName: String?
    /// 如 "历史色" / "常青色" / "新款"，nil 表示现款常规色
    public var seasonTag: String?

    public init(
        name: String,
        hex: String,
        imageURL: String? = nil,
        bundledImageName: String? = nil,
        seasonTag: String? = nil
    ) {
        self.name = name
        self.hex = Self.normalizedHex(hex)
        self.imageURL = imageURL
        self.bundledImageName = bundledImageName
        self.seasonTag = seasonTag
    }

    public var isHistoric: Bool {
        seasonTag?.contains("历史") == true
    }

    public static func normalizedHex(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        if cleaned.count == 3 {
            cleaned = cleaned.map { "\($0)\($0)" }.joined()
        }
        guard cleaned.count == 6, UInt32(cleaned, radix: 16) != nil else {
            return "#2B2E34"
        }
        return "#\(cleaned)"
    }

    public var rgb: (r: Double, g: Double, b: Double) {
        let cleaned = hex.dropFirst()
        let val = UInt32(cleaned, radix: 16) ?? 0x2B2E34
        let r = Double((val >> 16) & 0xFF) / 255.0
        let g = Double((val >> 8) & 0xFF) / 255.0
        let b = Double(val & 0xFF) / 255.0
        return (r, g, b)
    }

    public var hsv: HSVColor {
        let (r, g, b) = rgb
        let maxC = max(r, g, b)
        let minC = min(r, g, b)
        let delta = maxC - minC

        var h: Double = 0
        if delta > 0.0001 {
            if maxC == r {
                h = 60 * (((g - b) / delta).truncatingRemainder(dividingBy: 6))
            } else if maxC == g {
                h = 60 * (((b - r) / delta) + 2)
            } else {
                h = 60 * (((r - g) / delta) + 4)
            }
        }
        if h < 0 { h += 360 }
        let s = maxC <= 0.0001 ? 0 : delta / maxC
        return HSVColor(h: h, s: s, v: maxC)
    }

    public var family: ColorFamily {
        hsv.family
    }

    public var isNeutral: Bool {
        hsv.isAchromatic || family.isNeutral
    }

    /// 常见户外/日常穿搭色板
    public static let presets: [GearColor] = [
        GearColor(name: "曜石黑", hex: "#1C1E22"),
        GearColor(name: "炭岩灰", hex: "#434852"),
        GearColor(name: "雾影灰", hex: "#8B93A1"),
        GearColor(name: "冰川白", hex: "#ECEEF1"),
        GearColor(name: "骨白米", hex: "#DFD7C8"),
        GearColor(name: "荒漠卡其", hex: "#B59C78"),
        GearColor(name: "军绿橄榄", hex: "#4F5A41"),
        GearColor(name: "森林墨绿", hex: "#284B42"),
        GearColor(name: "鼠尾草绿", hex: "#7F9382"),
        GearColor(name: "海魂藏青", hex: "#22314A"),
        GearColor(name: "丹宁蓝", hex: "#4A6E96"),
        GearColor(name: "冰河蓝", hex: "#6CA6CD"),
        GearColor(name: "深海钴蓝", hex: "#265AA6"),
        GearColor(name: "铁锈橙", hex: "#C25934"),
        GearColor(name: "日落亮橙", hex: "#E06D2F"),
        GearColor(name: "勃艮第红", hex: "#6E2630"),
        GearColor(name: "姜黄", hex: "#C99A2E"),
        GearColor(name: "深棕咖啡", hex: "#543D30"),
        GearColor(name: "灰紫罗兰", hex: "#6F627D")
    ]

    /// 根据 RGB 匹配最接近的中文颜色名
    public static func closestNamed(toHex hex: String) -> GearColor {
        let target = GearColor(name: "", hex: hex)
        let (tr, tg, tb) = target.rgb
        let best = presets.min { a, b in
            let (ar, ag, ab) = a.rgb
            let (br, bg, bb) = b.rgb
            let da = (ar - tr) * (ar - tr) + (ag - tg) * (ag - tg) + (ab - tb) * (ab - tb)
            let db = (br - tr) * (br - tr) + (bg - tg) * (bg - tg) + (bb - tb) * (bb - tb)
            return da < db
        }
        return GearColor(name: best?.name ?? "自定义色", hex: target.hex)
    }

    /// 常见英文/中文官网颜色词映射到预设色
    public static func matchFromText(_ text: String) -> GearColor? {
        let lower = text.lowercased()
        let mappings: [(keywords: [String], color: GearColor)] = [
            (["obsidian", "black", "onyx", "pitch", "noir", "曜石黑", "黑色", "纯黑", "黑"], GearColor(name: "曜石黑", hex: "#1C1E22")),
            (["charcoal", "graphite", "dark grey", "dark gray", "forage", "slate", "炭灰", "深灰", "石墨"], GearColor(name: "炭岩灰", hex: "#434852")),
            (["grey", "gray", "silver", "ash", "fog", "cloud", "灰", "银灰", "浅灰"], GearColor(name: "雾影灰", hex: "#8B93A1")),
            (["white", "ivory", "chalk", "glacier", "白"], GearColor(name: "冰川白", hex: "#ECEEF1")),
            (["cream", "bone", "off-white", "ecru", "beige", "oat", "米白", "奶油", "燕麦", "骨白"], GearColor(name: "骨白米", hex: "#DFD7C8")),
            (["khaki", "sand", "tan", "taupe", "dune", "desert", "卡其", "沙色", "驼色"], GearColor(name: "荒漠卡其", hex: "#B59C78")),
            (["olive", "army", "tatsu", "moss", "军绿", "橄榄", "苔绿"], GearColor(name: "军绿橄榄", hex: "#4F5A41")),
            (["forest", "pine", "dark green", "emerald", "墨绿", "松绿", "深绿"], GearColor(name: "森林墨绿", hex: "#284B42")),
            (["sage", "eucalyptus", "green", "鼠尾草", "绿"], GearColor(name: "鼠尾草绿", hex: "#7F9382")),
            (["navy", "midnight", "kingfisher", "astral", "藏青", "海军蓝", "深蓝"], GearColor(name: "海魂藏青", hex: "#22314A")),
            (["indigo", "denim", "blue", "牛仔蓝", "丹宁"], GearColor(name: "丹宁蓝", hex: "#4A6E96")),
            (["glacier blue", "sky", "arctic", "ice", "天蓝", "冰蓝", "雾蓝"], GearColor(name: "冰河蓝", hex: "#6CA6CD")),
            (["cobalt", "royal", "sapphire", "钴蓝", "宝蓝", "蓝"], GearColor(name: "深海钴蓝", hex: "#265AA6")),
            (["rust", "terracotta", "brick", "clay", "铁锈", "砖红", "赤陶"], GearColor(name: "铁锈橙", hex: "#C25934")),
            (["orange", "solar", "dynasty", "amber", "橙", "橘"], GearColor(name: "日落亮橙", hex: "#E06D2F")),
            (["burgundy", "maroon", "wine", "crimson", "red", "酒红", "勃艮第", "红"], GearColor(name: "勃艮第红", hex: "#6E2630")),
            (["yellow", "mustard", "gold", "ochre", "姜黄", "黄"], GearColor(name: "姜黄", hex: "#C99A2E")),
            (["brown", "espresso", "coffee", "cocoa", "umber", "棕", "咖", "褐"], GearColor(name: "深棕咖啡", hex: "#543D30")),
            (["purple", "violet", "plum", "lavender", "紫"], GearColor(name: "灰紫罗兰", hex: "#6F627D"))
        ]
        for entry in mappings where entry.keywords.contains(where: { lower.contains($0) }) {
            return entry.color
        }
        return nil
    }
}
