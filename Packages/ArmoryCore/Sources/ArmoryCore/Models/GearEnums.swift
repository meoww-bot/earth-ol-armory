import Foundation

/// 装备槽位（对应 RPG 角色装备栏）
public enum GearSlot: String, Codable, CaseIterable, Identifiable, Sendable {
    case head
    case base
    case mid
    case shell
    case bottom
    case footwear
    case bag
    case accessory

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .head: return "头部"
        case .base: return "贴身层"
        case .mid: return "内搭/保暖层"
        case .shell: return "外壳/外套"
        case .bottom: return "下装"
        case .footwear: return "鞋履"
        case .bag: return "包袋"
        case .accessory: return "配件"
        }
    }

    public var shortName: String {
        switch self {
        case .head: return "头"
        case .base: return "贴身"
        case .mid: return "中层"
        case .shell: return "外壳"
        case .bottom: return "裤装"
        case .footwear: return "鞋"
        case .bag: return "包"
        case .accessory: return "配件"
        }
    }

    public var systemImage: String {
        switch self {
        case .head: return "cap.fill"
        case .base: return "tshirt"
        case .mid: return "sweater"
        case .shell: return "jacket"
        case .bottom: return "figure.walk"
        case .footwear: return "shoeprints.fill"
        case .bag: return "backpack"
        case .accessory: return "eyeglasses"
        }
    }

    /// 安全图标回退（兼容 iOS 17 SF Symbols）
    public var sfSymbol: String {
        switch self {
        case .head: return "crown.fill"
        case .base: return "tshirt.fill"
        case .mid: return "square.stack.3d.up.fill"
        case .shell: return "shield.fill"
        case .bottom: return "rectangle.split.2x1.fill"
        case .footwear: return "shoe.fill"
        case .bag: return "backpack.fill"
        case .accessory: return "sparkles"
        }
    }

    /// 推荐搭配时的槽位显示顺序
    public var sortOrder: Int {
        switch self {
        case .head: return 0
        case .shell: return 1
        case .mid: return 2
        case .base: return 3
        case .bottom: return 4
        case .footwear: return 5
        case .bag: return 6
        case .accessory: return 7
        }
    }

    /// 是否为必须穿搭核心槽位
    public var isCoreSlot: Bool {
        switch self {
        case .base, .bottom, .footwear: return true
        default: return false
        }
    }

    /// 默认建议清洗周期（穿几次后提示清洗）
    public var defaultWashInterval: Int {
        switch self {
        case .base: return 1
        case .mid: return 6
        case .shell: return 18
        case .bottom: return 5
        case .footwear: return 25
        case .head: return 10
        case .bag: return 30
        case .accessory: return 12
        }
    }
}

/// 装备稀有度（像 RPG 一样用颜色边框展示品质）
public enum GearRarity: String, Codable, CaseIterable, Identifiable, Comparable, Sendable {
    case common
    case uncommon
    case rare
    case epic
    case legendary

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .common: return "普通"
        case .uncommon: return "精良"
        case .rare: return "稀有"
        case .epic: return "史诗"
        case .legendary: return "传说"
        }
    }

    public var englishName: String {
        rawValue.uppercased()
    }

    public var hexColor: String {
        switch self {
        case .common: return "#9CA3AF"
        case .uncommon: return "#34D399"
        case .rare: return "#38BDF8"
        case .epic: return "#A78BFA"
        case .legendary: return "#F59E0B"
        }
    }

    public var rank: Int {
        switch self {
        case .common: return 0
        case .uncommon: return 1
        case .rare: return 2
        case .epic: return 3
        case .legendary: return 4
        }
    }

    public var powerMultiplier: Double {
        switch self {
        case .common: return 1.00
        case .uncommon: return 1.04
        case .rare: return 1.08
        case .epic: return 1.13
        case .legendary: return 1.18
        }
    }

    public static func < (lhs: GearRarity, rhs: GearRarity) -> Bool {
        lhs.rank < rhs.rank
    }
}

/// 装备当前状态
public enum GearStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case ready
    case equipped
    case washing
    case repairing
    case stored
    case retired

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .ready: return "可出战"
        case .equipped: return "穿着中"
        case .washing: return "清洗中"
        case .repairing: return "维修中"
        case .stored: return "收纳中"
        case .retired: return "已退役"
        }
    }

    public var canEquip: Bool {
        self == .ready || self == .equipped
    }

    public var hexColor: String {
        switch self {
        case .ready: return "#22C55E"
        case .equipped: return "#38BDF8"
        case .washing: return "#60A5FA"
        case .repairing: return "#F59E0B"
        case .stored: return "#94A3B8"
        case .retired: return "#64748B"
        }
    }
}

/// 耐久等级
public enum DurabilityGrade: String, Codable, CaseIterable, Sendable {
    case mint
    case good
    case worn
    case damaged
    case critical

    public var displayName: String {
        switch self {
        case .mint: return "全新"
        case .good: return "良好"
        case .worn: return "磨损"
        case .damaged: return "受损"
        case .critical: return "濒危"
        }
    }

    public var hexColor: String {
        switch self {
        case .mint: return "#34D399"
        case .good: return "#22C55E"
        case .worn: return "#FACC15"
        case .damaged: return "#FB923C"
        case .critical: return "#EF4444"
        }
    }

    public static func from(percentage: Double) -> DurabilityGrade {
        switch percentage {
        case 90...: return .mint
        case 65..<90: return .good
        case 40..<65: return .worn
        case 20..<40: return .damaged
        default: return .critical
        }
    }
}

/// 防水等级
public enum WaterproofLevel: String, Codable, CaseIterable, Identifiable, Comparable, Sendable {
    case none
    case waterRepellent
    case lightRain
    case heavyRain
    case stormHardshell

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .none: return "无防水"
        case .waterRepellent: return "防泼水 DWR"
        case .lightRain: return "防小雨"
        case .heavyRain: return "防中大雨"
        case .stormHardshell: return "暴雨硬壳"
        }
    }

    public var rank: Int {
        switch self {
        case .none: return 0
        case .waterRepellent: return 1
        case .lightRain: return 2
        case .heavyRain: return 3
        case .stormHardshell: return 4
        }
    }

    public static func from(score: Int) -> WaterproofLevel {
        switch score {
        case 90...: return .stormHardshell
        case 70..<90: return .heavyRain
        case 50..<70: return .lightRain
        case 28..<50: return .waterRepellent
        default: return .none
        }
    }

    public static func < (lhs: WaterproofLevel, rhs: WaterproofLevel) -> Bool {
        lhs.rank < rhs.rank
    }
}

/// 材质类别（影响耐久衰减与养护方式）
public enum MaterialCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case goreTex
    case syntheticShell
    case down
    case syntheticInsulation
    case fleece
    case merinoWool
    case woolCashmere
    case cotton
    case linen
    case denim
    case leather
    case knitBlend
    case technicalMesh
    case rubberVibram

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .goreTex: return "GORE-TEX/防水膜"
        case .syntheticShell: return "功能尼龙/软壳"
        case .down: return "天然羽绒"
        case .syntheticInsulation: return "化纤填充棉"
        case .fleece: return "抓绒/摇粒绒"
        case .merinoWool: return "美利奴羊毛"
        case .woolCashmere: return "羊毛/羊绒"
        case .cotton: return "纯棉"
        case .linen: return "亚麻"
        case .denim: return "丹宁牛仔"
        case .leather: return "真皮/翻毛皮"
        case .knitBlend: return "针织混纺"
        case .technicalMesh: return "机能网面"
        case .rubberVibram: return "橡胶/Vibram大底"
        }
    }

    /// 每次常规穿着的基础耐久消耗（百分点）
    public var baseWearPerUse: Double {
        switch self {
        case .goreTex: return 0.35
        case .syntheticShell: return 0.30
        case .down: return 0.25
        case .syntheticInsulation: return 0.28
        case .fleece: return 0.32
        case .merinoWool: return 0.45
        case .woolCashmere: return 0.55
        case .cotton: return 0.45
        case .linen: return 0.50
        case .denim: return 0.22
        case .leather: return 0.28
        case .knitBlend: return 0.48
        case .technicalMesh: return 0.52
        case .rubberVibram: return 0.26
        }
    }

    /// 清洗后恢复耐久的上限比例（相对当前缺口）
    public var careRecoveryBoost: Double {
        switch self {
        case .goreTex: return 8.0
        case .leather: return 10.0
        case .down: return 7.0
        case .merinoWool, .woolCashmere: return 5.0
        default: return 3.0
        }
    }

    /// 养护建议文案
    public var careTip: String {
        switch self {
        case .goreTex: return "温水轻柔机洗，烘干或低温熨烫激活 DWR 拒水涂层，避免柔顺剂。"
        case .syntheticShell: return "反面冷水轻洗，定期补喷 DWR 防泼水剂。"
        case .down: return "使用羽绒专用洗剂，低温烘干加羊毛球拍打恢复蓬松。"
        case .syntheticInsulation: return "轻柔机洗后平铺或低温烘干，避免长时间压缩存放。"
        case .fleece: return "反面装洗衣袋清洗，减少起球与微纤维脱落。"
        case .merinoWool: return "通风晾晒即可除味，冷水羊毛档手洗平铺阴干。"
        case .woolCashmere: return "避免频繁机洗，刷毛通风，季末干洗防蛀收纳。"
        case .cotton: return "冷水或温水洗涤，避免暴晒防褪色缩水。"
        case .linen: return "轻柔洗涤，半干时低温熨烫保持垂感。"
        case .denim: return "减少机洗频率，反面冷水洗保持落色。"
        case .leather: return "定期清理灰尘并涂抹保养油，远离暴雨与高温烘干。"
        case .knitBlend: return "装袋轻洗，切勿衣架悬挂湿晾以免变形。"
        case .technicalMesh: return "刷洗表面泥沙后阴干，避免烘干机破坏胶水。"
        case .rubberVibram: return "清除纹路石子与泥渍，避免长期暴晒老化。"
        }
    }
}

/// 穿搭场景
public enum OutfitScene: String, Codable, CaseIterable, Identifiable, Sendable {
    case commute
    case outdoor
    case rainyDay
    case sport
    case date
    case business
    case travel
    case casualHome

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .commute: return "日常通勤"
        case .outdoor: return "户外徒步"
        case .rainyDay: return "雨天防护"
        case .sport: return "运动健身"
        case .date: return "约会出街"
        case .business: return "商务会议"
        case .travel: return "差旅出行"
        case .casualHome: return "休闲居家"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .commute: return "tram.fill"
        case .outdoor: return "mountain.2.fill"
        case .rainyDay: return "cloud.rain.fill"
        case .sport: return "figure.run"
        case .date: return "heart.fill"
        case .business: return "briefcase.fill"
        case .travel: return "airplane"
        case .casualHome: return "house.fill"
        }
    }

    /// 场景活动产热偏移（负值表示需要穿更凉爽的装备）
    public var activityTempOffsetC: Double {
        switch self {
        case .sport: return -6.0
        case .outdoor: return -3.0
        case .commute: return -0.5
        case .travel: return 0.0
        case .rainyDay: return 0.5
        case .date: return 0.5
        case .business: return 1.0
        case .casualHome: return 2.0
        }
    }

    /// 该场景磨损倍率
    public var wearMultiplier: Double {
        switch self {
        case .outdoor: return 1.8
        case .sport: return 1.6
        case .rainyDay: return 1.4
        case .travel: return 1.3
        case .commute: return 1.0
        case .date: return 0.85
        case .business: return 0.85
        case .casualHome: return 0.5
        }
    }
}

/// 风格标签
public enum GearStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case gorpcore
    case techwear
    case minimalist
    case smartCasual
    case streetwear
    case sporty
    case workwear
    case vintage

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gorpcore: return "山系"
        case .techwear: return "机能"
        case .minimalist: return "极简"
        case .smartCasual: return "轻商务"
        case .streetwear: return "街头"
        case .sporty: return "运动"
        case .workwear: return "工装"
        case .vintage: return "复古"
        }
    }
}

/// 季节
public enum Season: String, Codable, CaseIterable, Identifiable, Sendable {
    case spring
    case summer
    case autumn
    case winter

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .spring: return "春"
        case .summer: return "夏"
        case .autumn: return "秋"
        case .winter: return "冬"
        }
    }
}

/// RPG 特殊词条（绿字效果）
public enum GearPerk: String, Codable, CaseIterable, Identifiable, Sendable {
    case seamTaped
    case pitZips
    case quickDry
    case odorControl
    case packable
    case uvProtection
    case dwrCoated
    case corduraArmor
    case articulatedFit
    case windBlocker
    case goreTexMembrane
    case gooseDown850
    case reflective
    case machineWashable
    case vibramGrip
    case wrinkleFree
    case antiStatic
    case breathableMesh

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .seamTaped: return "全压胶接缝"
        case .pitZips: return "腋下透气拉链"
        case .quickDry: return "速干排汗"
        case .odorControl: return "抑菌防臭"
        case .packable: return "便携自收纳"
        case .uvProtection: return "防晒 UPF50+"
        case .dwrCoated: return "DWR 拒水涂层"
        case .corduraArmor: return "Cordura 耐磨"
        case .articulatedFit: return "立体剪裁"
        case .windBlocker: return "防风锁温"
        case .goreTexMembrane: return "GORE-TEX 薄膜"
        case .gooseDown850: return "高蓬松鹅绒"
        case .reflective: return "夜行反光"
        case .machineWashable: return "机洗友好"
        case .vibramGrip: return "Vibram 强抓地"
        case .wrinkleFree: return "抗皱免烫"
        case .antiStatic: return "抗静电"
        case .breathableMesh: return "高透气网面"
        }
    }

    public var effectText: String {
        switch self {
        case .seamTaped: return "暴雨防渗 +10"
        case .pitZips: return "高湿度闷热惩罚 -30%"
        case .quickDry: return "出汗/淋雨恢复速度 +40%"
        case .odorControl: return "清洗周期 +2"
        case .packable: return "差旅评分 +12"
        case .uvProtection: return "强紫外线防护 +15"
        case .dwrCoated: return "荷叶拒水（需定期养护）"
        case .corduraArmor: return "耐久损耗 -25%"
        case .articulatedFit: return "机动灵活性 +8"
        case .windBlocker: return "强风体感保护 +12"
        case .goreTexMembrane: return "防水透气平衡核心"
        case .gooseDown850: return "极寒克重保暖比 +25%"
        case .reflective: return "夜间通勤安全 +10"
        case .machineWashable: return "维护成本低"
        case .vibramGrip: return "湿滑/山地防滑 +20"
        case .wrinkleFree: return "商务/差旅评分 +10"
        case .antiStatic: return "干燥冬季舒适 +8"
        case .breathableMesh: return "夏季散热 +15"
        }
    }

    public var wearReductionFactor: Double {
        switch self {
        case .corduraArmor: return 0.75
        case .vibramGrip: return 0.85
        default: return 1.0
        }
    }

    public var bonusWashInterval: Int {
        self == .odorControl ? 2 : 0
    }
}

/// 货币类型
public enum CurrencyCode: String, Codable, CaseIterable, Identifiable, Sendable {
    case CNY
    case USD
    case HKD
    case JPY
    case EUR
    case GBP

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .CNY: return "¥"
        case .USD: return "$"
        case .HKD: return "HK$"
        case .JPY: return "JP¥"
        case .EUR: return "€"
        case .GBP: return "£"
        }
    }

    /// 粗略折算人民币汇率（用于装备库总价值统计汇总）
    public var approxRateToCNY: Double {
        switch self {
        case .CNY: return 1.0
        case .USD: return 7.2
        case .HKD: return 0.92
        case .JPY: return 0.048
        case .EUR: return 7.8
        case .GBP: return 9.1
        }
    }
}

/// 养护事件类型
public enum MaintenanceAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case wash
    case dwrReproof
    case repair
    case airOut
    case store
    case retrieve
    case retire

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .wash: return "清洗保养"
        case .dwrReproof: return "补喷防水/护理"
        case .repair: return "专业修补"
        case .airOut: return "通风晾晒"
        case .store: return "换季收纳"
        case .retrieve: return "取出出战"
        case .retire: return "光荣退役"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .wash: return "bubbles.and.sparkles.fill"
        case .dwrReproof: return "drop.fill"
        case .repair: return "wrench.and.screwdriver.fill"
        case .airOut: return "wind"
        case .store: return "archivebox.fill"
        case .retrieve: return "tray.and.arrow.up.fill"
        case .retire: return "flag.checkered"
        }
    }
}

/// 天气状况归类（映射 WMO 天气代码）
public enum WeatherCondition: String, Codable, CaseIterable, Sendable {
    case clear
    case partlyCloudy
    case overcast
    case fog
    case drizzle
    case rain
    case heavyRain
    case snow
    case thunderstorm
    case windy

    public var displayName: String {
        switch self {
        case .clear: return "晴朗"
        case .partlyCloudy: return "多云"
        case .overcast: return "阴天"
        case .fog: return "雾霾"
        case .drizzle: return "小雨"
        case .rain: return "中雨"
        case .heavyRain: return "暴雨"
        case .snow: return "降雪"
        case .thunderstorm: return "雷暴"
        case .windy: return "大风"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .clear: return "sun.max.fill"
        case .partlyCloudy: return "cloud.sun.fill"
        case .overcast: return "cloud.fill"
        case .fog: return "cloud.fog.fill"
        case .drizzle: return "cloud.drizzle.fill"
        case .rain: return "cloud.rain.fill"
        case .heavyRain: return "cloud.heavyrain.fill"
        case .snow: return "cloud.snow.fill"
        case .thunderstorm: return "cloud.bolt.rain.fill"
        case .windy: return "wind"
        }
    }

    public var isWet: Bool {
        switch self {
        case .drizzle, .rain, .heavyRain, .snow, .thunderstorm:
            return true
        default:
            return false
        }
    }

    public var weatherWearMultiplier: Double {
        switch self {
        case .heavyRain, .thunderstorm: return 1.65
        case .rain, .snow: return 1.35
        case .drizzle, .windy: return 1.15
        default: return 1.0
        }
    }

    public var requiredWaterproofRank: Int {
        switch self {
        case .heavyRain, .thunderstorm: return 4
        case .rain: return 3
        case .drizzle, .snow: return 2
        default: return 0
        }
    }

    public static func fromWMOCode(_ code: Int, windSpeedKmh: Double = 0) -> WeatherCondition {
        switch code {
        case 0: return windSpeedKmh >= 35 ? .windy : .clear
        case 1, 2: return windSpeedKmh >= 35 ? .windy : .partlyCloudy
        case 3: return windSpeedKmh >= 35 ? .windy : .overcast
        case 45, 48: return .fog
        case 51, 53, 55, 56, 57: return .drizzle
        case 61, 63, 80, 81: return .rain
        case 65, 66, 67, 82: return .heavyRain
        case 71, 73, 75, 77, 85, 86: return .snow
        case 95, 96, 99: return .thunderstorm
        default: return windSpeedKmh >= 35 ? .windy : .partlyCloudy
        }
    }
}
