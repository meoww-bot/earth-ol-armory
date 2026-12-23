import Foundation

/// 预设装备百科条目（支持按中英文名、品牌、型号、面料、标签搜索一键导入）
public struct GearCatalogEntry: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var brand: String
    public var modelCode: String
    public var slot: GearSlot
    public var rarity: GearRarity
    public var material: MaterialCategory
    public var fabricDetail: String
    public var stats: GearStats
    public var tempRange: TempRange
    public var weightGrams: Int
    public var retailPriceCNY: Double
    public var perks: [GearPerk]
    public var styles: [GearStyle]
    public var scenes: [OutfitScene]
    public var seasons: [Season]
    public var defaultColors: [GearColor]
    public var imageURL: String? = nil
    public var officialURL: String?
    public var keywords: [String]
    public var summary: String

    public var displayTitle: String { "\(brand) \(name)" }

    /// 转换为可入库的 GearItem
    public func toGearItem(
        color: GearColor? = nil,
        purchasePrice: Double? = nil,
        purchaseDate: Date = Date(),
        size: String = "M"
    ) -> GearItem {
        let chosenColor = color ?? defaultColors.first ?? GearColor(name: "曜石黑", hex: "#1C1E22")
        return GearItem(
            name: name,
            brand: brand,
            modelCode: modelCode,
            slot: slot,
            rarity: rarity,
            primaryColor: chosenColor,
            officialColors: defaultColors,
            remoteImageURL: chosenColor.imageURL ?? imageURL ?? defaultColors.first?.imageURL,
            stats: stats,
            tempRange: tempRange,
            material: material,
            fabricDetail: fabricDetail,
            weightGrams: weightGrams,
            size: size,
            perks: perks,
            styles: styles,
            scenes: scenes,
            seasons: seasons,
            purchaseDate: purchaseDate,
            purchasePrice: purchasePrice ?? retailPriceCNY,
            retailPrice: retailPriceCNY,
            currency: .CNY,
            sourceURL: officialURL,
            notes: summary
        )
    }
}

/// 本地装备百科检索服务（内置始祖鸟/巴塔/萨洛蒙/优衣库/北面/迪桑特等 32 件经典装备）
public enum GearCatalogService {
    public static func search(query: String, slot: GearSlot? = nil) -> [GearCatalogEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = slot == nil ? allEntries : allEntries.filter { $0.slot == slot }
        guard !trimmed.isEmpty else { return base }

        let tokens = trimmed.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        let scored: [(entry: GearCatalogEntry, score: Int)] = base.compactMap { entry in
            let haystack = ([
                entry.name,
                entry.brand,
                entry.modelCode,
                entry.fabricDetail,
                entry.slot.displayName,
                entry.material.displayName,
                entry.summary
            ] + entry.keywords + entry.styles.map(\.displayName)).joined(separator: " ").lowercased()

            var score = 0
            for token in tokens {
                if !haystack.contains(token) { return nil }
                if entry.name.lowercased().contains(token) { score += 30 }
                if entry.brand.lowercased().contains(token) { score += 20 }
                if entry.modelCode.lowercased().contains(token) { score += 25 }
                if entry.keywords.contains(where: { $0.lowercased().contains(token) }) { score += 15 }
                score += 5
            }
            return (entry, score)
        }
        return scored.sorted { $0.score > $1.score }.map(\.entry)
    }

    public static let allEntries: [GearCatalogEntry] = [
        // MARK: - 始祖鸟 Arc'teryx
        GearCatalogEntry(
            id: "arcteryx-beta-lt",
            name: "Beta LT Jacket",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000007126",
            slot: .shell,
            rarity: .legendary,
            material: .goreTex,
            fabricDetail: "N40d 3L GORE-TEX with tricot backer",
            stats: GearStats(warmth: 34, waterproof: 96, windproof: 96, breathability: 68, mobility: 82, versatility: 90),
            tempRange: TempRange(minC: 4, maxC: 20, extremeMinC: -12),
            weightGrams: 395,
            retailPriceCNY: 4500,
            perks: [.goreTexMembrane, .seamTaped, .pitZips, .dwrCoated, .windBlocker, .articulatedFit],
            styles: [.gorpcore, .techwear, .minimalist],
            scenes: [.commute, .outdoor, .rainyDay, .travel],
            seasons: [.spring, .autumn, .winter],
            defaultColors: [
                GearColor(name: "Moondrop", hex: "#4C4050", imageURL: "https://images.arcteryx.com/details/1350x1710/S26-X000010552-Beta-SL-Jacket-Moondrop-Front-View.jpg"),
                GearColor(name: "Black 曜石黑", hex: "#090E0D"),
                GearColor(name: "Black Sapphire 藏青", hex: "#2A3137"),
                GearColor(name: "Forage 军绿", hex: "#4B5644")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/S26-X000010552-Beta-SL-Jacket-Moondrop-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/mens/beta-sl-jacket-0553",
            keywords: ["硬壳", "冲锋衣", "beta", "beta sl", "鸟", "三层压胶", "防水"],
            summary: "全能轻量 3L 硬壳，城市通勤与山地暴雨通杀的毕业级外壳。"
        ),
        GearCatalogEntry(
            id: "arcteryx-beta-ar",
            name: "Beta AR Jacket",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000009906",
            slot: .shell,
            rarity: .legendary,
            material: .goreTex,
            fabricDetail: "N40d & N80d 3L GORE-TEX Pro Most Rugged",
            stats: GearStats(warmth: 38, waterproof: 99, windproof: 98, breathability: 62, mobility: 78, versatility: 82),
            tempRange: TempRange(minC: 0, maxC: 17, extremeMinC: -18),
            weightGrams: 461,
            retailPriceCNY: 5600,
            perks: [.goreTexMembrane, .seamTaped, .pitZips, .dwrCoated, .windBlocker, .corduraArmor],
            styles: [.gorpcore, .techwear],
            scenes: [.outdoor, .rainyDay, .travel, .commute],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "Solitude / Void", hex: "#BABCC0", imageURL: "https://images.arcteryx.com/details/1350x1710/S26-X000009906-Beta-AR-Jacket-Solitude-Void-Front-View.jpg"),
                GearColor(name: "Black 曜石黑", hex: "#090E0D"),
                GearColor(name: "Dark Jade 墨绿", hex: "#24312D")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/S26-X000009906-Beta-AR-Jacket-Solitude-Void-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/mens/beta-ar-jacket-9906",
            keywords: ["硬壳", "冲锋衣", "beta ar", "gore-tex pro", "鸟", "暴雨"],
            summary: "高强度 Pro 级全天候硬壳，风暴防护拉满，耐磨耐造。"
        ),
        GearCatalogEntry(
            id: "arcteryx-atom-hoody",
            name: "Atom Hoody",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000009452",
            slot: .mid,
            rarity: .epic,
            material: .syntheticInsulation,
            fabricDetail: "Coreloft Compact 60 + Tyono 20",
            stats: GearStats(warmth: 78, waterproof: 46, windproof: 74, breathability: 78, mobility: 92, versatility: 94),
            tempRange: TempRange(minC: 2, maxC: 16, extremeMinC: -12),
            weightGrams: 370,
            retailPriceCNY: 2800,
            perks: [.packable, .quickDry, .dwrCoated, .articulatedFit, .windBlocker],
            styles: [.gorpcore, .minimalist, .techwear],
            scenes: [.commute, .outdoor, .travel, .date],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "Arctic Silk II", hex: "#EDE9E0", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009452-Atom-Hoody-Arctic-Silk-II-Women-s-Front-View.jpg"),
                GearColor(name: "Mistline", hex: "#CCCBD9", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009452-Atom-Hoody-Mistline-Women-s-Front-View.jpg"),
                GearColor(name: "Bracken", hex: "#7A6540", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009452-Atom-Hoody-Bracken-Women-s-Front-View.jpg"),
                GearColor(name: "Larch", hex: "#ECA825", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009452-Atom-Hoody-Larch-Women-s-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009452-Atom-Hoody-Arctic-Silk-II-Women-s-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/womens/atom-hoody-9452",
            keywords: ["棉服", "atom lt", "atom hoody", "中间层", "神衣", "始祖鸟"],
            summary: "可外穿也可塞进硬壳当神级保暖中层，潮湿环境依然锁温。"
        ),
        GearCatalogEntry(
            id: "arcteryx-gamma-hoody",
            name: "Gamma Hoody",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000009905",
            slot: .shell,
            rarity: .epic,
            material: .syntheticShell,
            fabricDetail: "Wee Burly Double Weave",
            stats: GearStats(warmth: 44, waterproof: 52, windproof: 84, breathability: 82, mobility: 93, versatility: 90),
            tempRange: TempRange(minC: 8, maxC: 21, extremeMinC: -2),
            weightGrams: 545,
            retailPriceCNY: 3200,
            perks: [.dwrCoated, .articulatedFit, .windBlocker, .quickDry],
            styles: [.gorpcore, .techwear, .sporty],
            scenes: [.commute, .outdoor, .travel, .sport],
            seasons: [.spring, .autumn],
            defaultColors: [
                GearColor(name: "Black", hex: "#090E0D", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009905-Gamma-Hoody-Black-Front-View.jpg"),
                GearColor(name: "Cloud", hex: "#4F5152", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009905-Gamma-Hoody-Cloud-Front-View.jpg"),
                GearColor(name: "Sea Salt", hex: "#D6CFBE", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009905-Gamma-Hoody-Sea-Salt-Front-View.jpg"),
                GearColor(name: "Ultima", hex: "#320C24", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009905-Gamma-Hoody-Ultima-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009905-Gamma-Hoody-Black-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/mens/gamma-hoody-9905",
            keywords: ["软壳", "gamma lt", "gamma", "始祖鸟", "防风", "春秋"],
            summary: "高弹透气软壳代表作，春秋风大微雨天气的机动之王。"
        ),
        GearCatalogEntry(
            id: "arcteryx-gamma-mx-hoody",
            name: "Gamma MX Hoody",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000008485",
            slot: .shell,
            rarity: .epic,
            material: .syntheticShell,
            fabricDetail: "Fortius 2.0 抓绒内里四向弹力软壳",
            stats: GearStats(warmth: 68, waterproof: 52, windproof: 85, breathability: 74, mobility: 91, versatility: 90),
            tempRange: TempRange(minC: -2, maxC: 14, extremeMinC: -12),
            weightGrams: 585,
            retailPriceCNY: 3800,
            perks: [.dwrCoated, .articulatedFit, .windBlocker, .corduraArmor],
            styles: [.gorpcore, .techwear, .minimalist],
            scenes: [.commute, .outdoor, .travel],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "Black Sapphire II", hex: "#2A3137", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008485-Gamma-MX-Hoody-Black-Sapphire-II-Front-View.jpg"),
                GearColor(name: "Dark Jade", hex: "#24312D", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008485-Gamma-MX-Hoody-Dark-Jade-Front-View.jpg"),
                GearColor(name: "Black", hex: "#090E0D", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008485-Gamma-MX-Hoody-Black-Front-View.jpg"),
                GearColor(name: "Sea Salt", hex: "#D6CFBE", imageURL: "https://images.arcteryx.com/details/1350x1710/S26-X000008485-Gamma-MX-Hoody-Sea-Salt-Front-View.jpg"),
                GearColor(name: "Stoneflash", hex: "#DCE0E5", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008485-Gamma-MX-Hoody-Stoneflash-Front-View.jpg"),
                GearColor(name: "Night Shade", hex: "#5A4E8C", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008485-Gamma-MX-Hoody-Night-Shade-Front-View.jpg"),
                GearColor(name: "Cloud", hex: "#4F5152", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008485-Gamma-MX-Hoody-Cloud-Front-View.jpg"),
                GearColor(name: "Spotlight", hex: "#2E2D33", imageURL: "https://images.arcteryx.com/details/1350x1710/S26-X000008485-Gamma-MX-Hoody-Spotlight-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008485-Gamma-MX-Hoody-Black-Sapphire-II-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/zh/shop/mens/gamma-mx-hoody-8485",
            keywords: ["软壳", "gamma mx", "加绒软壳", "始祖鸟", "fortius", "秋冬", "black sapphire"],
            summary: "始祖鸟经典保暖防风加绒软壳，兼具高机动与耐磨抗风。"
        ),
        GearCatalogEntry(
            id: "arcteryx-solano-down-hoody",
            name: "Solano Down Hoody",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000007524",
            slot: .shell,
            rarity: .legendary,
            material: .down,
            fabricDetail: "2L GORE-TEX INFINIUM WINDSTOPPER + 750FP 欧洲鹅绒",
            stats: GearStats(warmth: 90, waterproof: 76, windproof: 96, breathability: 60, mobility: 78, versatility: 92),
            tempRange: TempRange(minC: -12, maxC: 6, extremeMinC: -22),
            weightGrams: 530,
            retailPriceCNY: 4800,
            perks: [.windBlocker, .dwrCoated, .seamTaped, .gooseDown850],
            styles: [.minimalist, .gorpcore, .smartCasual],
            scenes: [.commute, .travel, .date, .business],
            seasons: [.winter],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Forage 军绿", hex: "#4B5644"),
                GearColor(name: "Black Sapphire 藏青", hex: "#1E2B3E"),
                GearColor(name: "Solitude 冰川灰白", hex: "#D6DCE2")
            ],
            officialURL: "https://arcteryx.com/us/en/shop/mens/solano-down-hoody",
            keywords: ["solano", "羽绒", "防风羽绒", "windstopper", "始祖鸟", "城市通勤"],
            summary: "城市机能防风羽绒标杆，外层防风拒水、内里 750 蓬鹅绒保暖干爽。"
        ),
        GearCatalogEntry(
            id: "arcteryx-andessa-down-jacket",
            name: "Andessa Down Jacket",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000007290",
            slot: .shell,
            rarity: .legendary,
            material: .goreTex,
            fabricDetail: "3L GORE-TEX 防水膜 + 750FP 欧洲鹅绒 + Coreloft 分区填充",
            stats: GearStats(warmth: 95, waterproof: 96, windproof: 98, breathability: 58, mobility: 76, versatility: 86),
            tempRange: TempRange(minC: -18, maxC: 2, extremeMinC: -28),
            weightGrams: 840,
            retailPriceCNY: 8200,
            perks: [.goreTexMembrane, .seamTaped, .windBlocker, .dwrCoated, .gooseDown850],
            styles: [.gorpcore, .minimalist, .techwear],
            scenes: [.outdoor, .travel, .commute, .rainyDay],
            seasons: [.winter],
            defaultColors: [
                GearColor(name: "Arctic Silk", hex: "#EDE9E0", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009948-Andessa-Down-Jacket-Arctic-Silk-Women-s-Front-View.jpg"),
                GearColor(name: "Kasumi", hex: "#A0ABD3", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009948-Andessa-Down-Jacket-Kasumi-Women-s-Front-View.jpg"),
                GearColor(name: "Black", hex: "#090E0D", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009948-Andessa-Down-Jacket-Black-Women-s-Front-View.jpg"),
                GearColor(name: "Alpine Rose", hex: "#CFB9BA", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009948-Andessa-Down-Jacket-Alpine-Rose-Women-s-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009948-Andessa-Down-Jacket-Black-Women-s-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/womens/andessa-down-jacket-9948",
            keywords: ["andessa", "滑雪羽绒", "防水羽绒", "gore-tex", "女款", "始祖鸟", "极寒"],
            summary: "旗舰级 3L GORE-TEX 防水羽绒滑雪夹克，严寒雨雪天一步到位。"
        ),
        GearCatalogEntry(
            id: "arcteryx-alpha-sv",
            name: "Alpha SV Jacket",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000009899",
            slot: .shell,
            rarity: .legendary,
            material: .goreTex,
            fabricDetail: "N100d Most Rugged 3L GORE-TEX Pro",
            stats: GearStats(warmth: 40, waterproof: 100, windproof: 100, breathability: 58, mobility: 75, versatility: 80),
            tempRange: TempRange(minC: -4, maxC: 15, extremeMinC: -24),
            weightGrams: 485,
            retailPriceCNY: 8200,
            perks: [.goreTexMembrane, .seamTaped, .pitZips, .dwrCoated, .windBlocker, .corduraArmor],
            styles: [.gorpcore, .techwear],
            scenes: [.outdoor, .rainyDay, .travel],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "24K Black", hex: "#2A292F", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009899-Alpha-SV-Jacket-24K-Black-Front-View.jpg"),
                GearColor(name: "Larch", hex: "#ECA825", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009899-Alpha-SV-Jacket-Larch-Front-View.jpg"),
                GearColor(name: "Stoneflash", hex: "#DCE0E5", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009899-Alpha-SV-Jacket-Stoneflash-Front-View.jpg"),
                GearColor(name: "Spotlight", hex: "#2E2D33", imageURL: "https://images.arcteryx.com/details/1350x1710/S26-X000009899-Alpha-SV-Jacket-Spotlight-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000009899-Alpha-SV-Jacket-24K-Black-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/mens/alpha-sv-jacket-9899",
            keywords: ["alpha sv", "硬壳", "天花板", "gore-tex pro", "始祖鸟", "暴雨"],
            summary: "始祖鸟镇店之宝 N100d 旗舰硬壳，极端暴风雪环境终极护甲。"
        ),
        GearCatalogEntry(
            id: "arcteryx-thorium-hoody",
            name: "Thorium Hoody",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000010657",
            slot: .shell,
            rarity: .legendary,
            material: .down,
            fabricDetail: "750FP 欧洲灰鹅绒 + Arato 30 耐磨面布",
            stats: GearStats(warmth: 95, waterproof: 38, windproof: 86, breathability: 46, mobility: 74, versatility: 86),
            tempRange: TempRange(minC: -16, maxC: 3, extremeMinC: -26),
            weightGrams: 530,
            retailPriceCNY: 4200,
            perks: [.gooseDown850, .packable, .windBlocker, .dwrCoated],
            styles: [.gorpcore, .minimalist],
            scenes: [.commute, .outdoor, .travel],
            seasons: [.winter],
            defaultColors: [
                GearColor(name: "Black", hex: "#090E0D", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010657-Thorium-Hoody-Black-Front-View.jpg"),
                GearColor(name: "Sea Salt", hex: "#D6CFBE", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010657-Thorium-Hoody-Sea-Salt-Front-View.jpg"),
                GearColor(name: "Bracken", hex: "#7A6540", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010657-Thorium-Hoody-Bracken-Front-View.jpg"),
                GearColor(name: "Blurple", hex: "#55547F", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010657-Thorium-Hoody-Blurple-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010657-Thorium-Hoody-Black-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/mens/thorium-hoody-0657",
            keywords: ["thorium", "羽绒服", "750蓬", "始祖鸟", "冬季"],
            summary: "比 Cerium 更耐磨耐造的冬季主力羽绒服，适合北方严寒单穿。"
        ),
        GearCatalogEntry(
            id: "arcteryx-atom-heavyweight",
            name: "Atom Heavyweight Hoody",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000007302",
            slot: .shell,
            rarity: .epic,
            material: .syntheticInsulation,
            fabricDetail: "Coreloft 120g/m² + Tyono 30",
            stats: GearStats(warmth: 88, waterproof: 48, windproof: 82, breathability: 70, mobility: 84, versatility: 90),
            tempRange: TempRange(minC: -8, maxC: 8, extremeMinC: -18),
            weightGrams: 475,
            retailPriceCNY: 3200,
            perks: [.packable, .quickDry, .dwrCoated, .windBlocker, .articulatedFit],
            styles: [.gorpcore, .minimalist, .techwear],
            scenes: [.commute, .outdoor, .travel],
            seasons: [.winter, .autumn],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Void 炭岩灰", hex: "#434852"),
                GearColor(name: "Forage 军绿", hex: "#4B5644")
            ],
            officialURL: "https://arcteryx.com/us/en/shop/mens/atom-heavyweight-hoody",
            keywords: ["atom ar", "atom heavyweight", "重磅棉服", "始祖鸟", "冬季"],
            summary: "原 Atom AR 升级款，120g 高保暖化纤棉，湿冷南方过冬神器。"
        ),
        GearCatalogEntry(
            id: "arcteryx-cerium-hoody",
            name: "Cerium Hoody",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000007313",
            slot: .shell,
            rarity: .legendary,
            material: .down,
            fabricDetail: "850FP 欧洲灰鹅绒 + Arato 15",
            stats: GearStats(warmth: 92, waterproof: 32, windproof: 82, breathability: 48, mobility: 78, versatility: 84),
            tempRange: TempRange(minC: -12, maxC: 6, extremeMinC: -24),
            weightGrams: 338,
            retailPriceCNY: 3800,
            perks: [.gooseDown850, .packable, .windBlocker, .dwrCoated],
            styles: [.gorpcore, .minimalist],
            scenes: [.commute, .outdoor, .travel],
            seasons: [.winter],
            defaultColors: [
                GearColor(name: "Black", hex: "#090E0D", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010554-Cerium-Hoody-Black-Women-s-Front-View.jpg"),
                GearColor(name: "Mongoose", hex: "#5D5348", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010554-Cerium-Hoody-Mongoose-Women-s-Front-View.jpg"),
                GearColor(name: "Mistline", hex: "#CCCBD9", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010554-Cerium-Hoody-Mistline-Women-s-Front-View.jpg"),
                GearColor(name: "Blurple", hex: "#55547F", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010554-Cerium-Hoody-Blurple-Women-s-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010554-Cerium-Hoody-Black-Women-s-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/womens/cerium-hoody-0554",
            keywords: ["羽绒", "鹅绒", "850", "cerium", "轻量化羽绒", "始祖鸟"],
            summary: "极轻量 850 蓬鹅绒服，暖重比爆表，可压缩收纳进小袋。"
        ),
        GearCatalogEntry(
            id: "arcteryx-kyanite-hoody",
            name: "Kyanite Hoody",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000008446",
            slot: .mid,
            rarity: .rare,
            material: .fleece,
            fabricDetail: "Polartec Power Stretch Pro",
            stats: GearStats(warmth: 68, waterproof: 12, windproof: 36, breathability: 80, mobility: 92, versatility: 88),
            tempRange: TempRange(minC: 8, maxC: 19, extremeMinC: -6),
            weightGrams: 390,
            retailPriceCNY: 1800,
            perks: [.articulatedFit, .machineWashable, .quickDry],
            styles: [.gorpcore, .minimalist, .sporty],
            scenes: [.commute, .outdoor, .casualHome, .travel],
            seasons: [.spring, .autumn, .winter],
            defaultColors: [
                GearColor(name: "Black", hex: "#090E0D", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008446-Kyanite-Hoody-Black-Front-View.jpg"),
                GearColor(name: "Cloud", hex: "#4F5152", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008446-Kyanite-Hoody-Cloud-Front-View.jpg"),
                GearColor(name: "Bracken", hex: "#7A6540", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008446-Kyanite-Hoody-Bracken-Front-View.jpg"),
                GearColor(name: "Ultima", hex: "#320C24", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008446-Kyanite-Hoody-Ultima-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000008446-Kyanite-Hoody-Black-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/mens/kyanite-hoody-8446",
            keywords: ["抓绒", "polartec", "kyanite", "中层", "始祖鸟"],
            summary: "亲肤弹力抓绒，室内单穿舒适，寒冬塞进外壳不显臃肿。"
        ),
        GearCatalogEntry(
            id: "arcteryx-gamma-pant",
            name: "Gamma Pant",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000010481",
            slot: .bottom,
            rarity: .epic,
            material: .syntheticShell,
            fabricDetail: "Fortius DW 2.0 四向弹力尼龙",
            stats: GearStats(warmth: 42, waterproof: 48, windproof: 72, breathability: 78, mobility: 95, versatility: 90),
            tempRange: TempRange(minC: 5, maxC: 24, extremeMinC: -8),
            weightGrams: 355,
            retailPriceCNY: 2200,
            perks: [.dwrCoated, .articulatedFit, .quickDry, .windBlocker],
            styles: [.gorpcore, .techwear, .minimalist],
            scenes: [.commute, .outdoor, .travel, .rainyDay],
            seasons: [.spring, .autumn, .winter],
            defaultColors: [
                GearColor(name: "Black", hex: "#090E0D", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010481-Gamma-Pant-Black-Front-View.jpg"),
                GearColor(name: "Cloud", hex: "#4F5152", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010481-Gamma-Pant-Cloud-Front-View.jpg"),
                GearColor(name: "Black Sapphire", hex: "#323441", imageURL: "https://images.arcteryx.com/details/1350x1710/S26-X000010481-Gamma-Pant-Black-Sapphire-Front-View.jpg"),
                GearColor(name: "Rune", hex: "#A79E92", imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010481-Gamma-Pant-Rune-Front-View.jpg")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F26-X000010481-Gamma-Pant-Black-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/mens/gamma-pant-0481",
            keywords: ["软壳裤", "gamma", "神裤", "户外裤", "始祖鸟"],
            summary: "立体剪裁四向弹力户外长裤，防泼水耐磨，通勤徒步无缝切换。"
        ),
        GearCatalogEntry(
            id: "arcteryx-mantis-26",
            name: "Mantis 26 Backpack",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000009825",
            slot: .bag,
            rarity: .rare,
            material: .syntheticShell,
            fabricDetail: "420d 再生聚酯纤维防泼水",
            stats: GearStats(warmth: 0, waterproof: 58, windproof: 60, breathability: 66, mobility: 88, versatility: 92),
            tempRange: TempRange(minC: -15, maxC: 40),
            weightGrams: 840,
            retailPriceCNY: 1600,
            perks: [.dwrCoated, .articulatedFit, .corduraArmor],
            styles: [.gorpcore, .minimalist, .techwear],
            scenes: [.commute, .travel, .outdoor, .business],
            seasons: [.spring, .summer, .autumn, .winter],
            defaultColors: [
                GearColor(name: "Black", hex: "#090E0D", imageURL: "https://images.arcteryx.com/details/1350x1710/F25-X000009825-Mantis-26-Backpack-Black-Front-View.jpg"),
                GearColor(name: "Rune 荒漠卡其", hex: "#B59C78"),
                GearColor(name: "Cloud 雾影灰", hex: "#8B93A1")
            ],
            imageURL: "https://images.arcteryx.com/details/1350x1710/F25-X000009825-Mantis-26-Backpack-Black-Front-View.jpg",
            officialURL: "https://arcteryx.com/us/en/shop/mantis-26-backpack-9825",
            keywords: ["双肩包", "背包", "mantis", "26l", "通勤包", "始祖鸟"],
            summary: "26L 城市通勤与周末轻徒步黄金容量背包，背负舒适颜值高。"
        ),

        // MARK: - Patagonia 巴塔哥尼亚
        GearCatalogEntry(
            id: "patagonia-r1-air-zip-neck",
            name: "R1 Air Zip-Neck",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "40245",
            slot: .mid,
            rarity: .epic,
            material: .fleece,
            fabricDetail: "5.7oz 100% 再生聚酯中空锯齿抓绒 (HeiQ Pure 抑菌)",
            stats: GearStats(warmth: 66, waterproof: 10, windproof: 26, breathability: 95, mobility: 94, versatility: 88),
            tempRange: TempRange(minC: 4, maxC: 18, extremeMinC: -12),
            weightGrams: 289,
            retailPriceCNY: 1399,
            perks: [.quickDry, .odorControl, .packable, .breathableMesh, .machineWashable],
            styles: [.gorpcore, .sporty, .minimalist],
            scenes: [.outdoor, .commute, .sport, .travel],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Pitch Blue 深海蓝", hex: "#263B59"),
                GearColor(name: "Forge Grey 锻造灰", hex: "#4A4F55"),
                GearColor(name: "Basin Green 松林绿", hex: "#3F5446")
            ],
            officialURL: "https://www.patagonia.com/product/mens-r1-air-zip-neck-fleece/40245.html",
            keywords: ["r1 air", "巴塔", "抓绒", "动态保暖", "中空绒", "半拉链", "徒步中层"],
            summary: "户外动态保暖天花板，锯齿中空纱极速排汗不闷热，硬壳最佳内胆。"
        ),
        GearCatalogEntry(
            id: "patagonia-r1-air-hoody",
            name: "R1 Air Full-Zip Hoody",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "40255",
            slot: .mid,
            rarity: .epic,
            material: .fleece,
            fabricDetail: "5.7oz 100% 再生聚酯中空锯齿抓绒 + 贴合风帽",
            stats: GearStats(warmth: 70, waterproof: 10, windproof: 28, breathability: 94, mobility: 93, versatility: 90),
            tempRange: TempRange(minC: 2, maxC: 17, extremeMinC: -14),
            weightGrams: 366,
            retailPriceCNY: 1699,
            perks: [.quickDry, .odorControl, .packable, .breathableMesh, .machineWashable],
            styles: [.gorpcore, .sporty, .minimalist],
            scenes: [.outdoor, .commute, .sport, .travel],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Forge Grey 锻造灰", hex: "#4A4F55"),
                GearColor(name: "Pitch Blue 深海蓝", hex: "#263B59"),
                GearColor(name: "Oar Tan 卡其沙", hex: "#B59C78")
            ],
            officialURL: "https://www.patagonia.com/product/mens-r1-air-full-zip-hoody/40255.html",
            keywords: ["r1 air", "连帽", "全拉链", "巴塔", "抓绒", "中层"],
            summary: "R1 Air 全拉链连帽版，穿脱方便，早晚通勤与高海拔拉练通吃。"
        ),
        GearCatalogEntry(
            id: "patagonia-r2-techface-hoody",
            name: "R2 TechFace Hoody",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "83730",
            slot: .shell,
            rarity: .epic,
            material: .syntheticShell,
            fabricDetail: "7.6oz 高蓬松格绒 + 耐磨防风软壳面布 + DWR",
            stats: GearStats(warmth: 76, waterproof: 46, windproof: 78, breathability: 82, mobility: 92, versatility: 90),
            tempRange: TempRange(minC: 0, maxC: 15, extremeMinC: -12),
            weightGrams: 485,
            retailPriceCNY: 1999,
            perks: [.dwrCoated, .windBlocker, .articulatedFit, .corduraArmor, .quickDry],
            styles: [.gorpcore, .techwear, .sporty],
            scenes: [.outdoor, .commute, .travel, .sport],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Smolder Blue 烟熏蓝", hex: "#3A4E63"),
                GearColor(name: "Pine Needle Green 松针绿", hex: "#3B4A3E"),
                GearColor(name: "Nouveau Green 鼠尾草绿", hex: "#6F8374")
            ],
            officialURL: "https://www.patagonia.com/product/mens-r2-techface-hoody/83730.html",
            keywords: ["r2 techface", "r2", "巴塔", "抓绒软壳", "防风抓绒", "连帽"],
            summary: "兼顾抓绒保暖与软壳防风耐磨的跨界神衣，对标 Gamma MX 的高性价比之选。"
        ),
        GearCatalogEntry(
            id: "patagonia-r2-techface-jacket",
            name: "R2 TechFace Jacket",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "83625",
            slot: .mid,
            rarity: .epic,
            material: .syntheticShell,
            fabricDetail: "7.6oz 高蓬松格绒 + 耐磨软壳面布 + DWR（立领无帽）",
            stats: GearStats(warmth: 74, waterproof: 44, windproof: 76, breathability: 84, mobility: 93, versatility: 92),
            tempRange: TempRange(minC: 2, maxC: 16, extremeMinC: -10),
            weightGrams: 380,
            retailPriceCNY: 1799,
            perks: [.dwrCoated, .windBlocker, .articulatedFit, .quickDry],
            styles: [.gorpcore, .minimalist, .smartCasual],
            scenes: [.commute, .outdoor, .travel],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Smolder Blue 烟熏蓝", hex: "#3A4E63"),
                GearColor(name: "Forge Grey 锻造灰", hex: "#4A4F55")
            ],
            officialURL: "https://www.patagonia.com/product/mens-r2-techface-jacket/83625.html",
            keywords: ["r2 techface", "r2", "立领", "巴塔", "抓绒", "中层"],
            summary: "无帽立领版 R2 TechFace，塞进硬壳领口完全不打架，通勤利落。"
        ),
        GearCatalogEntry(
            id: "patagonia-houdini-jacket",
            name: "Houdini Jacket 皮肤风衣",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "24142",
            slot: .shell,
            rarity: .rare,
            material: .syntheticShell,
            fabricDetail: "1.2oz 100% 再生防撕裂尼龙 + DWR",
            stats: GearStats(warmth: 18, waterproof: 44, windproof: 90, breathability: 72, mobility: 96, versatility: 88),
            tempRange: TempRange(minC: 12, maxC: 26, extremeMinC: 4),
            weightGrams: 105,
            retailPriceCNY: 999,
            perks: [.packable, .windBlocker, .dwrCoated, .uvProtection, .reflective],
            styles: [.gorpcore, .sporty, .minimalist],
            scenes: [.sport, .outdoor, .travel, .commute],
            seasons: [.spring, .summer, .autumn],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Abundant Blue 晴空蓝", hex: "#3C6E9C"),
                GearColor(name: "Thermal Blue 冰河蓝", hex: "#6CA6CD"),
                GearColor(name: "Clement Blue", hex: "#507898")
            ],
            officialURL: "https://www.patagonia.com/product/mens-houdini-windbreaker-jacket/24142.html",
            keywords: ["houdini", "皮肤衣", "风衣", "超轻", "105g", "巴塔", "越野跑"],
            summary: "仅 105g 可塞进胸袋挂钥匙扣，春夏防风防晒防阵雨常备皮肤衣。"
        ),
        GearCatalogEntry(
            id: "patagonia-down-sweater-hoody",
            name: "Down Sweater Hoody",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "84702",
            slot: .shell,
            rarity: .epic,
            material: .down,
            fabricDetail: "800FP 鹅绒 + NetPlus 再生渔网尼龙",
            stats: GearStats(warmth: 91, waterproof: 34, windproof: 84, breathability: 48, mobility: 78, versatility: 88),
            tempRange: TempRange(minC: -12, maxC: 6, extremeMinC: -22),
            weightGrams: 420,
            retailPriceCNY: 2799,
            perks: [.gooseDown850, .packable, .windBlocker, .dwrCoated],
            styles: [.gorpcore, .minimalist, .vintage],
            scenes: [.commute, .outdoor, .travel],
            seasons: [.winter],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Navy Blue 藏青", hex: "#22314A"),
                GearColor(name: "Pine Needle Green 松针绿", hex: "#3B4A3E")
            ],
            officialURL: "https://www.patagonia.com/product/mens-down-sweater-hoody/84702.html",
            keywords: ["down sweater", "排骨羽绒", "800蓬", "巴塔", "羽绒服"],
            summary: "巴塔经典 800 蓬排骨羽绒，轻盈耐穿，环保渔网面料抗撕裂。"
        ),
        GearCatalogEntry(
            id: "patagonia-baggies-5",
            name: "Baggies Shorts 5\" 速干短裤",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "57022",
            slot: .bottom,
            rarity: .uncommon,
            material: .syntheticShell,
            fabricDetail: "4.5oz NetPlus 再生尼龙 + 快干网衬 + DWR",
            stats: GearStats(warmth: 8, waterproof: 40, windproof: 35, breathability: 92, mobility: 96, versatility: 90),
            tempRange: TempRange(minC: 22, maxC: 38, extremeMinC: 18),
            weightGrams: 204,
            retailPriceCNY: 599,
            perks: [.quickDry, .dwrCoated, .machineWashable],
            styles: [.gorpcore, .sporty, .streetwear],
            scenes: [.casualHome, .travel, .sport, .outdoor],
            seasons: [.summer],
            defaultColors: [
                GearColor(name: "Black 曜石黑", hex: "#1C1E22"),
                GearColor(name: "Ash Tan 卡其灰", hex: "#B59C78"),
                GearColor(name: "Tidepool Blue 潮池蓝", hex: "#4A6E96"),
                GearColor(name: "Basin Green 松林绿", hex: "#3F5446")
            ],
            officialURL: "https://www.patagonia.com/product/mens-baggies-shorts-5-inch/57022.html",
            keywords: ["baggies", "短裤", "巴塔", "速干", "沙滩裤", "夏季"],
            summary: "水陆两栖夏日神裤，速干耐磨，山系露营与日常休闲出镜率拉满。"
        ),
        GearCatalogEntry(
            id: "patagonia-better-sweater",
            name: "Better Sweater 1/4-Zip",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "25523",
            slot: .mid,
            rarity: .rare,
            material: .fleece,
            fabricDetail: "10oz 再生聚酯针织面抓绒",
            stats: GearStats(warmth: 72, waterproof: 14, windproof: 42, breathability: 72, mobility: 78, versatility: 88),
            tempRange: TempRange(minC: 6, maxC: 18, extremeMinC: -8),
            weightGrams: 505,
            retailPriceCNY: 1299,
            perks: [.machineWashable, .antiStatic],
            styles: [.gorpcore, .smartCasual, .vintage],
            scenes: [.commute, .casualHome, .travel, .date],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "炭岩灰", hex: "#434852"),
                GearColor(name: "海魂藏青", hex: "#22314A"),
                GearColor(name: "骨白米", hex: "#DFD7C8")
            ],
            officialURL: "https://www.patagonia.com/product/mens-better-sweater-quarter-zip-fleece/25523.html",
            keywords: ["抓绒", "半拉链", "巴塔", "better sweater", "针织抓绒"],
            summary: "外层似毛衣、内里是温暖抓绒，兼具山系与轻商务质感。"
        ),
        GearCatalogEntry(
            id: "patagonia-torrentshell-3l",
            name: "Torrentshell 3L Jacket",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "85241",
            slot: .shell,
            rarity: .epic,
            material: .goreTex,
            fabricDetail: "H2No Performance Standard 3L",
            stats: GearStats(warmth: 30, waterproof: 92, windproof: 92, breathability: 58, mobility: 78, versatility: 85),
            tempRange: TempRange(minC: 6, maxC: 22, extremeMinC: -8),
            weightGrams: 400,
            retailPriceCNY: 1699,
            perks: [.seamTaped, .pitZips, .dwrCoated, .packable, .windBlocker],
            styles: [.gorpcore, .minimalist],
            scenes: [.commute, .rainyDay, .outdoor, .travel],
            seasons: [.spring, .autumn, .summer],
            defaultColors: [
                GearColor(name: "森林墨绿", hex: "#284B42"),
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "海魂藏青", hex: "#22314A")
            ],
            officialURL: "https://www.patagonia.com/product/mens-torrentshell-3l-rain-jacket/85241.html",
            keywords: ["雨衣", "冲锋衣", "硬壳", "巴塔", "h2no", "性价比"],
            summary: "性价比极高的 3L 防水硬壳，可塞进口袋便携防暴雨。"
        ),
        GearCatalogEntry(
            id: "patagonia-nano-puff",
            name: "Nano Puff Jacket",
            brand: "Patagonia 巴塔哥尼亚",
            modelCode: "84212",
            slot: .mid,
            rarity: .epic,
            material: .syntheticInsulation,
            fabricDetail: "PrimaLoft Gold Eco 60g",
            stats: GearStats(warmth: 76, waterproof: 42, windproof: 80, breathability: 68, mobility: 86, versatility: 88),
            tempRange: TempRange(minC: 1, maxC: 15, extremeMinC: -14),
            weightGrams: 337,
            retailPriceCNY: 1999,
            perks: [.packable, .dwrCoated, .windBlocker, .quickDry],
            styles: [.gorpcore, .minimalist],
            scenes: [.commute, .travel, .outdoor],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "海魂藏青", hex: "#22314A"),
                GearColor(name: "铁锈橙", hex: "#C25934"),
                GearColor(name: "曜石黑", hex: "#1C1E22")
            ],
            keywords: ["棉服", "p棉", "primaloft", "巴塔", "nano puff"],
            summary: "经典格纹 P 棉夹克，防风轻便、自收纳体积小巧。"
        ),

        // MARK: - 北面 / 迪桑特 / 萨洛蒙 / 鞋履
        GearCatalogEntry(
            id: "tnf-1996-nuptse",
            name: "1996 Retro Nuptse Jacket",
            brand: "The North Face 北面",
            modelCode: "NF0A3C8D",
            slot: .shell,
            rarity: .epic,
            material: .down,
            fabricDetail: "700FP 鹅绒 + 抗撕裂尼龙",
            stats: GearStats(warmth: 96, waterproof: 35, windproof: 88, breathability: 38, mobility: 64, versatility: 82),
            tempRange: TempRange(minC: -16, maxC: 4, extremeMinC: -26),
            weightGrams: 720,
            retailPriceCNY: 2698,
            perks: [.windBlocker, .dwrCoated, .packable],
            styles: [.streetwear, .gorpcore, .vintage],
            scenes: [.commute, .travel, .date],
            seasons: [.winter],
            defaultColors: [
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "深棕咖啡", hex: "#543D30"),
                GearColor(name: "军绿橄榄", hex: "#4F5A41")
            ],
            keywords: ["羽绒服", "1996", "北面", "nuptse", "700蓬"],
            summary: "复古面包廓形 700 蓬鹅绒服，北方严寒街头常青树。"
        ),
        GearCatalogEntry(
            id: "descente-mizusawa",
            name: "水泽羽绒服 Mizusawa Anchor",
            brand: "Descente Allterrain",
            modelCode: "DAMWGK31U",
            slot: .shell,
            rarity: .legendary,
            material: .down,
            fabricDetail: "热压无针孔防水羽绒 90/10",
            stats: GearStats(warmth: 95, waterproof: 88, windproof: 94, breathability: 58, mobility: 72, versatility: 88),
            tempRange: TempRange(minC: -15, maxC: 5, extremeMinC: -24),
            weightGrams: 980,
            retailPriceCNY: 6800,
            perks: [.seamTaped, .windBlocker, .pitZips, .dwrCoated],
            styles: [.techwear, .minimalist, .smartCasual],
            scenes: [.commute, .business, .rainyDay, .travel],
            seasons: [.winter],
            defaultColors: [
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "炭岩灰", hex: "#434852"),
                GearColor(name: "海魂藏青", hex: "#22314A")
            ],
            keywords: ["迪桑特", "水泽", "羽绒", "防水羽绒", "allterrain"],
            summary: "日本匠心热压无车缝防水羽绒，兼顾商务极简与暴雪防护。"
        ),
        GearCatalogEntry(
            id: "salomon-xt6-gtx",
            name: "XT-6 GTX",
            brand: "Salomon 萨洛蒙",
            modelCode: "L41663500",
            slot: .footwear,
            rarity: .epic,
            material: .goreTex,
            fabricDetail: "ePE GORE-TEX + Contagrip",
            stats: GearStats(warmth: 42, waterproof: 92, windproof: 86, breathability: 56, mobility: 88, versatility: 86),
            tempRange: TempRange(minC: -4, maxC: 26, extremeMinC: -10),
            weightGrams: 714,
            retailPriceCNY: 1698,
            perks: [.goreTexMembrane, .vibramGrip, .corduraArmor],
            styles: [.gorpcore, .techwear, .streetwear],
            scenes: [.commute, .rainyDay, .outdoor, .travel],
            seasons: [.spring, .autumn, .winter],
            defaultColors: [
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "骨白米", hex: "#DFD7C8"),
                GearColor(name: "雾影灰", hex: "#8B93A1")
            ],
            officialURL: "https://www.salomon.com/en-us/shop/product/xt-6-gore-tex-lg9153.html",
            keywords: ["鞋", "萨洛蒙", "xt-6", "xt6", "gtx", "防水鞋", "山系"],
            summary: "山系穿搭神鞋防水版，暴雨踩水不湿袜，抓地与颜值兼备。"
        ),
        GearCatalogEntry(
            id: "nb-990v6",
            name: "Made in USA 990v6",
            brand: "New Balance",
            modelCode: "M990GL6",
            slot: .footwear,
            rarity: .rare,
            material: .leather,
            fabricDetail: "猪八革翻毛皮 + FuelCell 缓震",
            stats: GearStats(warmth: 36, waterproof: 22, windproof: 46, breathability: 78, mobility: 92, versatility: 94),
            tempRange: TempRange(minC: 4, maxC: 30, extremeMinC: -2),
            weightGrams: 640,
            retailPriceCNY: 1899,
            perks: [.breathableMesh],
            styles: [.minimalist, .vintage, .streetwear],
            scenes: [.commute, .date, .travel, .casualHome],
            seasons: [.spring, .summer, .autumn],
            defaultColors: [
                GearColor(name: "雾影灰", hex: "#8B93A1"),
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "海魂藏青", hex: "#22314A")
            ],
            keywords: ["元祖灰", "990v6", "nb", "慢跑鞋", "通勤鞋"],
            summary: "脚感天花板美产元祖灰，百搭一切裤型；注意翻毛皮怕大雨。"
        ),
        GearCatalogEntry(
            id: "nike-pegasus-trail-gtx",
            name: "Pegasus Trail 4 GORE-TEX",
            brand: "Nike",
            modelCode: "DJ7926",
            slot: .footwear,
            rarity: .rare,
            material: .goreTex,
            fabricDetail: "GORE-TEX Invisible Fit + React",
            stats: GearStats(warmth: 34, waterproof: 88, windproof: 82, breathability: 60, mobility: 92, versatility: 78),
            tempRange: TempRange(minC: 0, maxC: 27, extremeMinC: -6),
            weightGrams: 570,
            retailPriceCNY: 1199,
            perks: [.goreTexMembrane, .reflective, .quickDry],
            styles: [.sporty, .techwear],
            scenes: [.sport, .rainyDay, .outdoor, .commute],
            seasons: [.spring, .autumn, .winter],
            defaultColors: [
                GearColor(name: "炭岩灰", hex: "#434852"),
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "军绿橄榄", hex: "#4F5A41")
            ],
            keywords: ["跑鞋", "越野", "防水", "nike", "飞马", "gtx"],
            summary: "雨天慢跑与湿滑通勤好搭档，轻弹包裹感出色。"
        ),
        GearCatalogEntry(
            id: "hoka-tor-ultra-low",
            name: "Anacapa 2 Low GTX",
            brand: "HOKA",
            modelCode: "1141632",
            slot: .footwear,
            rarity: .epic,
            material: .rubberVibram,
            fabricDetail: "Vibram Megagrip + GORE-TEX",
            stats: GearStats(warmth: 44, waterproof: 92, windproof: 84, breathability: 58, mobility: 84, versatility: 82),
            tempRange: TempRange(minC: -6, maxC: 24, extremeMinC: -12),
            weightGrams: 840,
            retailPriceCNY: 1599,
            perks: [.goreTexMembrane, .vibramGrip, .corduraArmor],
            styles: [.gorpcore, .workwear],
            scenes: [.outdoor, .rainyDay, .travel, .commute],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "荒漠卡其", hex: "#B59C78"),
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "军绿橄榄", hex: "#4F5A41")
            ],
            keywords: ["hoka", "vibram", "徒步鞋", "厚底", "gtx", "防水"],
            summary: "Vibram 黄金大底配厚底缓震，重装徒步与湿滑路面利器。"
        ),

        // MARK: - 优衣库 / 日常基础层 / 裤装 / 配件
        GearCatalogEntry(
            id: "uniqlo-u-crew-tee",
            name: "U 系列重磅圆领短袖 T 恤",
            brand: "Uniqlo 优衣库",
            modelCode: "455365",
            slot: .base,
            rarity: .common,
            material: .cotton,
            fabricDetail: "100% 重磅精梳棉",
            stats: GearStats(warmth: 12, waterproof: 5, windproof: 10, breathability: 88, mobility: 92, versatility: 95),
            tempRange: TempRange(minC: 20, maxC: 35, extremeMinC: 10),
            weightGrams: 240,
            retailPriceCNY: 99,
            perks: [.machineWashable],
            styles: [.minimalist, .streetwear],
            scenes: [.commute, .casualHome, .date, .travel],
            seasons: [.summer, .spring, .autumn],
            defaultColors: [
                GearColor(name: "冰川白", hex: "#ECEEF1"),
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "雾影灰", hex: "#8B93A1"),
                GearColor(name: "军绿橄榄", hex: "#4F5A41")
            ],
            keywords: ["短袖", "t恤", "打底", "白t", "优衣库", "u系列"],
            summary: "版型硬挺百搭不透肉，叠穿打底与夏日单穿神级耗材。"
        ),
        GearCatalogEntry(
            id: "uniqlo-airism-tee",
            name: "AIRism 棉混纺宽松五分袖",
            brand: "Uniqlo 优衣库",
            modelCode: "465185",
            slot: .base,
            rarity: .uncommon,
            material: .knitBlend,
            fabricDetail: "棉外层 + AIRism 凉感内里",
            stats: GearStats(warmth: 10, waterproof: 5, windproof: 8, breathability: 95, mobility: 95, versatility: 92),
            tempRange: TempRange(minC: 22, maxC: 37, extremeMinC: 14),
            weightGrams: 210,
            retailPriceCNY: 149,
            perks: [.quickDry, .breathableMesh, .machineWashable],
            styles: [.minimalist, .sporty],
            scenes: [.commute, .sport, .travel, .casualHome],
            seasons: [.summer],
            defaultColors: [
                GearColor(name: "骨白米", hex: "#DFD7C8"),
                GearColor(name: "炭岩灰", hex: "#434852"),
                GearColor(name: "海魂藏青", hex: "#22314A")
            ],
            keywords: ["airism", "凉感", "速干", "短袖", "优衣库", "夏季"],
            summary: "湿热盛夏救星，凉感排汗不黏身，性价比极高。"
        ),
        GearCatalogEntry(
            id: "icebreaker-merino-200",
            name: "200 Oasis 美利奴长袖打底",
            brand: "Icebreaker",
            modelCode: "IB104376",
            slot: .base,
            rarity: .rare,
            material: .merinoWool,
            fabricDetail: "100% 200gsm 新西兰美利奴羊毛",
            stats: GearStats(warmth: 62, waterproof: 8, windproof: 22, breathability: 90, mobility: 90, versatility: 86),
            tempRange: TempRange(minC: 4, maxC: 18, extremeMinC: -15),
            weightGrams: 225,
            retailPriceCNY: 799,
            perks: [.odorControl, .quickDry, .antiStatic],
            styles: [.gorpcore, .minimalist],
            scenes: [.outdoor, .travel, .commute],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "海魂藏青", hex: "#22314A"),
                GearColor(name: "炭岩灰", hex: "#434852")
            ],
            keywords: ["美利奴", "羊毛打底", "贴身层", "防臭", "merino", "徒步"],
            summary: "湿态保暖且多日连穿无异味，长途差旅与徒步灵魂贴身层。"
        ),
        GearCatalogEntry(
            id: "uniqlo-heattech-ultra",
            name: "Heattech 高舒暖长袖内衣",
            brand: "Uniqlo 优衣库",
            modelCode: "461001",
            slot: .base,
            rarity: .uncommon,
            material: .knitBlend,
            fabricDetail: "发热纤维 + 拉绒内里",
            stats: GearStats(warmth: 64, waterproof: 4, windproof: 20, breathability: 74, mobility: 90, versatility: 80),
            tempRange: TempRange(minC: -4, maxC: 13, extremeMinC: -16),
            weightGrams: 215,
            retailPriceCNY: 149,
            perks: [.antiStatic, .machineWashable],
            styles: [.minimalist],
            scenes: [.commute, .travel, .casualHome],
            seasons: [.winter, .autumn],
            defaultColors: [
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "炭岩灰", hex: "#434852"),
                GearColor(name: "冰川白", hex: "#ECEEF1")
            ],
            keywords: ["保暖内衣", "heattech", "秋衣", "优衣库", "冬季"],
            summary: "冬季轻薄锁温打底，避免穿成米其林。"
        ),
        GearCatalogEntry(
            id: "muji-oxford-shirt",
            name: "水洗牛津纺长袖衬衫",
            brand: "MUJI 无印良品",
            modelCode: "AB102",
            slot: .base,
            rarity: .common,
            material: .cotton,
            fabricDetail: "100% 有机棉牛津纺",
            stats: GearStats(warmth: 26, waterproof: 6, windproof: 22, breathability: 84, mobility: 78, versatility: 92),
            tempRange: TempRange(minC: 15, maxC: 27, extremeMinC: 6),
            weightGrams: 280,
            retailPriceCNY: 198,
            perks: [.machineWashable],
            styles: [.minimalist, .smartCasual],
            scenes: [.commute, .business, .date, .travel],
            seasons: [.spring, .autumn, .summer],
            defaultColors: [
                GearColor(name: "冰川白", hex: "#ECEEF1"),
                GearColor(name: "冰河蓝", hex: "#6CA6CD"),
                GearColor(name: "鼠尾草绿", hex: "#7F9382")
            ],
            keywords: ["衬衫", "牛津纺", "muji", "无印良品", "通勤"],
            summary: "干净耐看的日系通勤基础衬衫，单穿叠穿都体面。"
        ),
        GearCatalogEntry(
            id: "cos-merino-knit",
            name: "美利奴圆领针织毛衣",
            brand: "COS",
            modelCode: "COS-MRN-01",
            slot: .mid,
            rarity: .rare,
            material: .merinoWool,
            fabricDetail: "100% 精纺美利奴羊毛",
            stats: GearStats(warmth: 70, waterproof: 8, windproof: 28, breathability: 78, mobility: 76, versatility: 92),
            tempRange: TempRange(minC: 6, maxC: 19, extremeMinC: -8),
            weightGrams: 360,
            retailPriceCNY: 890,
            perks: [.odorControl, .wrinkleFree],
            styles: [.minimalist, .smartCasual],
            scenes: [.business, .date, .commute],
            seasons: [.autumn, .winter, .spring],
            defaultColors: [
                GearColor(name: "炭岩灰", hex: "#434852"),
                GearColor(name: "骨白米", hex: "#DFD7C8"),
                GearColor(name: "深棕咖啡", hex: "#543D30")
            ],
            keywords: ["毛衣", "针织", "cos", "极简", "商务"],
            summary: "细腻垂感精纺毛衣，约会与商务会议高质感中层。"
        ),
        GearCatalogEntry(
            id: "cos-wool-overcoat",
            name: "双面呢极简廓形大衣",
            brand: "COS",
            modelCode: "COS-OVC-08",
            slot: .shell,
            rarity: .epic,
            material: .woolCashmere,
            fabricDetail: "75% 绵羊毛 / 25% 再生尼龙",
            stats: GearStats(warmth: 82, waterproof: 18, windproof: 66, breathability: 62, mobility: 56, versatility: 92),
            tempRange: TempRange(minC: 0, maxC: 13, extremeMinC: -10),
            weightGrams: 1350,
            retailPriceCNY: 2290,
            perks: [.wrinkleFree],
            styles: [.minimalist, .smartCasual],
            scenes: [.business, .date, .commute],
            seasons: [.winter, .autumn],
            defaultColors: [
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "深棕咖啡", hex: "#543D30"),
                GearColor(name: "荒漠卡其", hex: "#B59C78")
            ],
            keywords: ["大衣", "羊毛", "呢子", "cos", "通勤", "约会"],
            summary: "气场满分剪裁长款大衣，干爽冬日商务与约会利器。"
        ),
        GearCatalogEntry(
            id: "gramicci-pant",
            name: "Gramicci Pant 攀岩休闲裤",
            brand: "Gramicci",
            modelCode: "G102-OGT",
            slot: .bottom,
            rarity: .rare,
            material: .cotton,
            fabricDetail: "有机斜纹重磅棉 + 菱形裆部",
            stats: GearStats(warmth: 44, waterproof: 16, windproof: 46, breathability: 78, mobility: 92, versatility: 90),
            tempRange: TempRange(minC: 8, maxC: 25, extremeMinC: -4),
            weightGrams: 465,
            retailPriceCNY: 899,
            perks: [.articulatedFit, .machineWashable],
            styles: [.gorpcore, .workwear, .vintage],
            scenes: [.commute, .travel, .date, .outdoor],
            seasons: [.spring, .autumn, .winter],
            defaultColors: [
                GearColor(name: "荒漠卡其", hex: "#B59C78"),
                GearColor(name: "军绿橄榄", hex: "#4F5A41"),
                GearColor(name: "曜石黑", hex: "#1C1E22")
            ],
            keywords: ["攀岩裤", "gramicci", "工装裤", "卡其裤", "山系"],
            summary: "自带织带腰带与 180° 开胯剪裁，山系男孩衣柜常备神裤。"
        ),
        GearCatalogEntry(
            id: "levis-501",
            name: "501 Original 直筒牛仔裤",
            brand: "Levi's",
            modelCode: "00501",
            slot: .bottom,
            rarity: .uncommon,
            material: .denim,
            fabricDetail: "12.5oz 纯棉原色丹宁",
            stats: GearStats(warmth: 52, waterproof: 12, windproof: 58, breathability: 54, mobility: 62, versatility: 94),
            tempRange: TempRange(minC: 5, maxC: 23, extremeMinC: -6),
            weightGrams: 620,
            retailPriceCNY: 699,
            perks: [.corduraArmor],
            styles: [.vintage, .workwear, .streetwear],
            scenes: [.commute, .date, .travel, .casualHome],
            seasons: [.spring, .autumn, .winter],
            defaultColors: [
                GearColor(name: "丹宁蓝", hex: "#4A6E96"),
                GearColor(name: "海魂藏青", hex: "#22314A"),
                GearColor(name: "曜石黑", hex: "#1C1E22")
            ],
            keywords: ["牛仔裤", "501", "levis", "丹宁", "直筒"],
            summary: "越穿越贴身的经典直筒丹宁，极耐造、极低耐久衰减。"
        ),
        GearCatalogEntry(
            id: "uniqlo-ultra-stretch-short",
            name: "Ultra Stretch 速干短裤",
            brand: "Uniqlo 优衣库",
            modelCode: "464940",
            slot: .bottom,
            rarity: .common,
            material: .syntheticShell,
            fabricDetail: "四向弹力速干梭织",
            stats: GearStats(warmth: 8, waterproof: 22, windproof: 20, breathability: 95, mobility: 96, versatility: 80),
            tempRange: TempRange(minC: 24, maxC: 38, extremeMinC: 18),
            weightGrams: 180,
            retailPriceCNY: 149,
            perks: [.quickDry, .articulatedFit, .machineWashable],
            styles: [.sporty, .minimalist],
            scenes: [.sport, .casualHome, .travel, .commute],
            seasons: [.summer],
            defaultColors: [
                GearColor(name: "炭岩灰", hex: "#434852"),
                GearColor(name: "军绿橄榄", hex: "#4F5A41"),
                GearColor(name: "曜石黑", hex: "#1C1E22")
            ],
            keywords: ["短裤", "速干", "运动裤", "夏天", "优衣库"],
            summary: "闷热夏季通勤运动必备，轻量不粘腿。"
        ),
        GearCatalogEntry(
            id: "arcteryx-bird-toque",
            name: "Bird Head Toque 冷帽",
            brand: "Arc'teryx 始祖鸟",
            modelCode: "X000006756",
            slot: .head,
            rarity: .uncommon,
            material: .merinoWool,
            fabricDetail: "50% 美利奴羊毛 / 50% 再生聚酯",
            stats: GearStats(warmth: 78, waterproof: 14, windproof: 45, breathability: 76, mobility: 96, versatility: 88),
            tempRange: TempRange(minC: -18, maxC: 10, extremeMinC: -28),
            weightGrams: 95,
            retailPriceCNY: 450,
            perks: [.odorControl, .packable],
            styles: [.gorpcore, .streetwear],
            scenes: [.commute, .outdoor, .travel],
            seasons: [.winter, .autumn],
            defaultColors: [
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "铁锈橙", hex: "#C25934"),
                GearColor(name: "雾影灰", hex: "#8B93A1")
            ],
            keywords: ["冷帽", "针织帽", "始祖鸟", "保暖帽"],
            summary: "冬日防风保暖又能提亮全身造型的始祖鸟经典小配件。"
        ),
        GearCatalogEntry(
            id: "montbell-cap",
            name: "OD Cap 速干防晒鸭舌帽",
            brand: "Montbell",
            modelCode: "1118678",
            slot: .head,
            rarity: .uncommon,
            material: .syntheticShell,
            fabricDetail: "70D 防泼水尼龙 + 吸汗带",
            stats: GearStats(warmth: 10, waterproof: 56, windproof: 48, breathability: 88, mobility: 98, versatility: 86),
            tempRange: TempRange(minC: 12, maxC: 38),
            weightGrams: 62,
            retailPriceCNY: 220,
            perks: [.uvProtection, .quickDry, .dwrCoated, .packable],
            styles: [.gorpcore, .sporty],
            scenes: [.outdoor, .rainyDay, .sport, .travel],
            seasons: [.spring, .summer, .autumn],
            defaultColors: [
                GearColor(name: "炭岩灰", hex: "#434852"),
                GearColor(name: "荒漠卡其", hex: "#B59C78"),
                GearColor(name: "海魂藏青", hex: "#22314A")
            ],
            keywords: ["帽子", "鸭舌帽", "防晒帽", "montbell", "速干"],
            summary: "仅 62g 可折叠塞裤兜，防晒防毛毛雨一把抓。"
        ),
        GearCatalogEntry(
            id: "acne-wool-scarf",
            name: "流苏纯羊毛围巾",
            brand: "Acne Studios",
            modelCode: "CA0210",
            slot: .accessory,
            rarity: .rare,
            material: .woolCashmere,
            fabricDetail: "100% 意大利初剪羊毛",
            stats: GearStats(warmth: 86, waterproof: 8, windproof: 58, breathability: 72, mobility: 88, versatility: 90),
            tempRange: TempRange(minC: -15, maxC: 10),
            weightGrams: 260,
            retailPriceCNY: 1600,
            perks: [.antiStatic],
            styles: [.minimalist, .smartCasual, .vintage],
            scenes: [.commute, .date, .business, .travel],
            seasons: [.winter, .autumn],
            defaultColors: [
                GearColor(name: "雾影灰", hex: "#8B93A1"),
                GearColor(name: "勃艮第红", hex: "#6E2630"),
                GearColor(name: "荒漠卡其", hex: "#B59C78")
            ],
            keywords: ["围巾", "羊毛", "acne", "保暖", "约会"],
            summary: "全身黑灰时围一条低饱和彩围巾，立刻点亮冬日氛围。"
        ),
        GearCatalogEntry(
            id: "rayban-wayfarer",
            name: "Wayfarer 偏光墨镜",
            brand: "Ray-Ban",
            modelCode: "RB2140",
            slot: .accessory,
            rarity: .rare,
            material: .syntheticShell,
            fabricDetail: "板材镜框 + G-15 偏光镜片",
            stats: GearStats(warmth: 0, waterproof: 70, windproof: 60, breathability: 100, mobility: 95, versatility: 92),
            tempRange: TempRange(minC: 10, maxC: 40),
            weightGrams: 45,
            retailPriceCNY: 1280,
            perks: [.uvProtection],
            styles: [.minimalist, .vintage, .streetwear],
            scenes: [.travel, .date, .commute, .outdoor],
            seasons: [.spring, .summer, .autumn],
            defaultColors: [
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "深棕咖啡", hex: "#543D30")
            ],
            keywords: ["墨镜", "太阳镜", "防晒", "rayban", "雷朋"],
            summary: "高紫外线晴天出行护眼同时提升面部线条感。"
        ),
        GearCatalogEntry(
            id: "mystery-ranch-sling",
            name: "Indie 10L 机能斜挎包",
            brand: "Mystery Ranch 神秘农场",
            modelCode: "MR-INDIE",
            slot: .bag,
            rarity: .rare,
            material: .syntheticShell,
            fabricDetail: "330D Robic 耐磨尼龙",
            stats: GearStats(warmth: 0, waterproof: 64, windproof: 65, breathability: 60, mobility: 92, versatility: 84),
            tempRange: TempRange(minC: -15, maxC: 40),
            weightGrams: 420,
            retailPriceCNY: 790,
            perks: [.corduraArmor, .dwrCoated],
            styles: [.gorpcore, .workwear, .streetwear],
            scenes: [.commute, .date, .travel, .outdoor],
            seasons: [.spring, .summer, .autumn, .winter],
            defaultColors: [
                GearColor(name: "军绿橄榄", hex: "#4F5A41"),
                GearColor(name: "曜石黑", hex: "#1C1E22"),
                GearColor(name: "荒漠卡其", hex: "#B59C78")
            ],
            keywords: ["斜挎包", "邮差包", "神秘农场", "包"],
            summary: "轻出行黄金尺寸，塞雨伞/水壶/微单刚好合适。"
        )
    ]
}
