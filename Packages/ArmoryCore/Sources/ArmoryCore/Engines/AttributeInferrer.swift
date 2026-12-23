import Foundation

/// 关键词智能属性推断器（用于自定义录入与官网链接解析后的补全）
public enum AttributeInferrer {
    public struct InferenceResult: Sendable {
        public var slot: GearSlot
        public var rarity: GearRarity
        public var material: MaterialCategory
        public var stats: GearStats
        public var tempRange: TempRange
        public var perks: [GearPerk]
        public var styles: [GearStyle]
        public var scenes: [OutfitScene]
        public var seasons: [Season]
        public var inferredColor: GearColor?
    }

    public static func infer(from text: String, priceCNY: Double? = nil) -> InferenceResult {
        let lower = text.lowercased()

        // 1. 推断槽位
        let slot: GearSlot
        if containsAny(lower, ["hat", "cap", "beanie", "toque", "bucket", "帽", "冷帽", "棒球帽", "渔夫帽"]) {
            slot = .head
        } else if containsAny(lower, ["backpack", "pack", "tote", "sling", "duffel", "bag", "背包", "双肩包", "邮差包", "托特", "胸包", "包"]) {
            slot = .bag
        } else if containsAny(lower, ["shoe", "boot", "sneaker", "runner", "trainer", "sandal", "loafer", "xt-6", "speedcross", "鞋", "靴", "运动鞋", "徒步鞋", "跑鞋"]) {
            slot = .footwear
        } else if containsAny(lower, ["pant", "trouser", "jean", "denim", "short", "jogger", "tight", "chino", "cargo", "裤", "牛仔", "短裤", "工装裤", "长裤"]) {
            slot = .bottom
        } else if containsAny(lower, ["glove", "scarf", "belt", "sunglass", "watch", "sock", "neck gaiter", "手套", "围巾", "腰带", "墨镜", "眼镜", "袜", "脖套"]) {
            slot = .accessory
        } else if containsAny(lower, ["hardshell", "shell jacket", "beta", "alpha", "theta", "zeta", "rain jacket", "parka", "overcoat", "trench", "coat", "down jacket", "cerium", "thorium", "puffer", "atom", "macai", "冲锋衣", "硬壳", "外套", "羽绒服", "大衣", "风衣", "棉服", "夹克", "软壳"]) {
            slot = .shell
        } else if containsAny(lower, ["fleece", "hoodie", "hoody", "sweatshirt", "sweater", "cardigan", "vest", "knit", "pullover", "kyanite", "better sweater", "抓绒", "摇粒绒", "卫衣", "毛衣", "针织", "马甲", "开衫", "中层"]) {
            slot = .mid
        } else {
            slot = .base
        }

        // 2. 推断材质与词条
        var perks: [GearPerk] = []
        var material: MaterialCategory = .cotton

        let isGoreTex = containsAny(lower, ["gore-tex", "goretex", "gtx", "3l ", "e-ptfe", "h2no", "dryvent", "防水膜", "硬壳", "冲锋衣"])
        let isDown = containsAny(lower, ["down", "goose", "850", "900", "700", "羽绒", "鹅绒", "鸭绒"])
        let isSyntheticInsul = containsAny(lower, ["coreloft", "primaloft", "thermoball", "atom", "padded", "棉服", "化纤棉", "夹棉"])
        let isFleece = containsAny(lower, ["fleece", "polartec", "sherpa", "抓绒", "摇粒绒"])
        let isMerino = containsAny(lower, ["merino", "smartwool", "icebreaker", "美利奴"])
        let isCashmereWool = containsAny(lower, ["cashmere", "wool", "羊绒", "羊毛", "毛呢"])
        let isDenim = containsAny(lower, ["denim", "selvedge", "jean", "牛仔", "丹宁"])
        let isLeather = containsAny(lower, ["leather", "suede", "nubuck", "真皮", "牛皮", "羊皮", "翻毛皮"])
        let isLinen = containsAny(lower, ["linen", "亚麻", "麻"])
        let isCordura = containsAny(lower, ["cordura", "ripstop", "耐磨"])
        let isSoftshell = containsAny(lower, ["softshell", "gamma", "windstopper", "nylon", "尼龙", "软壳", "速干", "airism", "dri-fit", "heattech"])

        if isGoreTex {
            material = .goreTex
            perks.append(contentsOf: [.goreTexMembrane, .seamTaped, .dwrCoated, .windBlocker])
        } else if isDown {
            material = .down
            perks.append(contentsOf: [.gooseDown850, .packable, .windBlocker])
        } else if isSyntheticInsul {
            material = .syntheticInsulation
            perks.append(contentsOf: [.packable, .quickDry, .windBlocker])
        } else if isFleece {
            material = .fleece
            perks.append(contentsOf: [.machineWashable])
        } else if isMerino {
            material = .merinoWool
            perks.append(contentsOf: [.odorControl, .quickDry])
        } else if isCashmereWool {
            material = .woolCashmere
        } else if isLeather {
            material = .leather
        } else if isDenim {
            material = .denim
        } else if isLinen {
            material = .linen
            perks.append(.breathableMesh)
        } else if isSoftshell {
            material = .syntheticShell
            perks.append(contentsOf: [.quickDry, .articulatedFit])
        } else if slot == .footwear {
            material = .technicalMesh
        }

        if isCordura { perks.append(.corduraArmor) }
        if containsAny(lower, ["pit zip", "pitzip", "腋下拉链", "透气拉链"]) { perks.append(.pitZips) }
        if containsAny(lower, ["vibram", "contagrip", "mega grip", "megagrip"]) { perks.append(.vibramGrip) }
        if containsAny(lower, ["upf", "uv", "防晒"]) { perks.append(.uvProtection) }
        if containsAny(lower, ["reflective", "反光"]) { perks.append(.reflective) }
        if containsAny(lower, ["dwr", "water-repellent", "water repellent", "防泼水", "拒水"]) && !perks.contains(.dwrCoated) {
            perks.append(.dwrCoated)
        }
        if containsAny(lower, ["packable", "lightweight", "轻量化", "便携"]) && !perks.contains(.packable) {
            perks.append(.packable)
        }
        if containsAny(lower, ["quick dry", "quick-dry", "dry", "速干", "排汗"]) && !perks.contains(.quickDry) {
            perks.append(.quickDry)
        }
        if containsAny(lower, ["articulated", "stretch", "立体剪裁", "弹力"]) && !perks.contains(.articulatedFit) {
            perks.append(.articulatedFit)
        }

        perks = Array(NSOrderedSet(array: perks)) as? [GearPerk] ?? perks

        // 3. 估算六维属性与温区
        var stats: GearStats
        var tempRange: TempRange
        var styles: [GearStyle] = []
        var scenes: [OutfitScene] = [.commute]
        var seasons: [Season] = [.spring, .autumn]

        if isGoreTex && slot == .shell {
            stats = GearStats(warmth: 38, waterproof: 96, windproof: 96, breathability: 64, mobility: 78, versatility: 84)
            tempRange = TempRange(minC: 4, maxC: 20, extremeMinC: -12)
            styles = [.gorpcore, .techwear]
            scenes = [.commute, .outdoor, .rainyDay, .travel]
            seasons = [.spring, .autumn, .winter]
        } else if isDown && slot == .shell {
            stats = GearStats(warmth: 94, waterproof: 35, windproof: 85, breathability: 42, mobility: 62, versatility: 76)
            tempRange = TempRange(minC: -18, maxC: 5, extremeMinC: -28)
            styles = [.gorpcore, .minimalist]
            scenes = [.commute, .outdoor, .travel]
            seasons = [.winter]
        } else if isSyntheticInsul && slot == .shell {
            stats = GearStats(warmth: 78, waterproof: 48, windproof: 76, breathability: 70, mobility: 85, versatility: 88)
            tempRange = TempRange(minC: -2, maxC: 14, extremeMinC: -15)
            styles = [.gorpcore, .minimalist]
            scenes = [.commute, .outdoor, .travel]
            seasons = [.autumn, .winter, .spring]
        } else if isSoftshell && slot == .shell {
            stats = GearStats(warmth: 48, waterproof: 52, windproof: 82, breathability: 78, mobility: 90, versatility: 86)
            tempRange = TempRange(minC: 8, maxC: 22, extremeMinC: -2)
            styles = [.gorpcore, .techwear]
            scenes = [.commute, .outdoor, .sport, .travel]
            seasons = [.spring, .autumn]
        } else if slot == .mid {
            stats = GearStats(
                warmth: isFleece ? 72 : (isCashmereWool ? 76 : 58),
                waterproof: 12,
                windproof: isFleece ? 38 : 30,
                breathability: 74,
                mobility: 82,
                versatility: 84
            )
            tempRange = isFleece || isCashmereWool
                ? TempRange(minC: 6, maxC: 18, extremeMinC: -8)
                : TempRange(minC: 12, maxC: 23, extremeMinC: 2)
            styles = isFleece ? [.gorpcore, .vintage] : [.minimalist, .smartCasual]
            scenes = [.commute, .travel, .casualHome]
            seasons = [.autumn, .winter, .spring]
        } else if slot == .base {
            let isHeat = containsAny(lower, ["heattech", "thermal", "保暖", "加绒", "长袖"])
            let isTee = containsAny(lower, ["tee", "t-shirt", "polo", "short sleeve", "短袖", "t恤"])
            if isHeat || isMerino {
                stats = GearStats(warmth: 58, waterproof: 5, windproof: 18, breathability: 88, mobility: 90, versatility: 86)
                tempRange = TempRange(minC: 8, maxC: 22, extremeMinC: -10)
                seasons = [.spring, .autumn, .winter]
            } else if isTee {
                stats = GearStats(warmth: 12, waterproof: 5, windproof: 8, breathability: 92, mobility: 94, versatility: 90)
                tempRange = TempRange(minC: 21, maxC: 35, extremeMinC: 12)
                seasons = [.summer, .spring]
            } else {
                stats = GearStats(warmth: 28, waterproof: 8, windproof: 20, breathability: 82, mobility: 84, versatility: 88)
                tempRange = TempRange(minC: 16, maxC: 28, extremeMinC: 6)
                seasons = [.spring, .autumn, .summer]
            }
            styles = [.minimalist]
            scenes = [.commute, .casualHome, .date, .travel]
        } else if slot == .bottom {
            let isShort = containsAny(lower, ["short", "短裤"])
            stats = GearStats(
                warmth: isShort ? 12 : (isDenim ? 56 : 42),
                waterproof: isGoreTex ? 90 : (isSoftshell ? 48 : 14),
                windproof: isGoreTex ? 92 : (isDenim ? 60 : 48),
                breathability: isShort ? 92 : (isDenim ? 48 : 76),
                mobility: isDenim ? 58 : 88,
                versatility: 86
            )
            tempRange = isShort
                ? TempRange(minC: 22, maxC: 36, extremeMinC: 18)
                : TempRange(minC: 4, maxC: 24, extremeMinC: -8)
            styles = isDenim ? [.vintage, .workwear] : [.gorpcore, .minimalist]
            scenes = [.commute, .travel, .date]
            seasons = isShort ? [.summer] : [.spring, .autumn, .winter]
        } else if slot == .footwear {
            let isGtxShoe = isGoreTex || containsAny(lower, ["gtx", "防水"])
            stats = GearStats(
                warmth: isLeather ? 52 : 34,
                waterproof: isGtxShoe ? 92 : (isLeather ? 55 : 22),
                windproof: isGtxShoe ? 85 : 42,
                breathability: isGtxShoe ? 54 : 84,
                mobility: 88,
                versatility: 84
            )
            tempRange = TempRange(minC: -4, maxC: 28, extremeMinC: -12)
            styles = isGtxShoe ? [.gorpcore, .techwear] : [.sporty, .minimalist]
            scenes = isGtxShoe ? [.commute, .outdoor, .rainyDay, .travel] : [.commute, .sport, .date, .travel]
            seasons = [.spring, .summer, .autumn, .winter]
        } else if slot == .shell {
            stats = GearStats(warmth: 62, waterproof: 28, windproof: 60, breathability: 60, mobility: 70, versatility: 84)
            tempRange = TempRange(minC: 4, maxC: 18, extremeMinC: -6)
            styles = [.minimalist, .smartCasual]
            scenes = [.commute, .date, .business]
            seasons = [.autumn, .winter, .spring]
        } else {
            stats = GearStats(warmth: 25, waterproof: 40, windproof: 35, breathability: 68, mobility: 88, versatility: 85)
            tempRange = TempRange(minC: -5, maxC: 35, extremeMinC: -10)
            styles = [.minimalist, .gorpcore]
            scenes = [.commute, .travel, .outdoor]
            seasons = [.spring, .summer, .autumn, .winter]
        }

        // 4. 估算稀有度（结合品牌/科技面料/价格）
        let isLegendaryBrand = containsAny(lower, ["arc'teryx", "arcteryx", "veilance", "始祖鸟", "klattermusen", "攀山鼠", "canada goose", "moncler", "stone island", "acrnm", "acronym"])
        let isEpicBrand = containsAny(lower, ["patagonia", "巴塔哥尼亚", "descente", "迪桑特", "salomon", "萨洛蒙", "norrona", "老人头", "mammut", "猛犸象", "and wander", "goldwin"])
        let isRareBrand = containsAny(lower, ["north face", "tnf", "北面", "montbell", "nike", "new balance", "asics", "columbia", "lululemon", "cos", "muji", "无印良品", "uniqlo", "优衣库"])
        let rarity: GearRarity
        if (isLegendaryBrand && (isGoreTex || isDown || (priceCNY ?? 0) >= 3500)) || (priceCNY ?? 0) >= 4800 {
            rarity = .legendary
        } else if isLegendaryBrand || isEpicBrand || isGoreTex || (priceCNY ?? 0) >= 2000 {
            rarity = .epic
        } else if isRareBrand && (priceCNY ?? 0) >= 600 || isDown || isMerino {
            rarity = .rare
        } else if (priceCNY ?? 0) >= 280 || isFleece || isSoftshell {
            rarity = .uncommon
        } else {
            rarity = .common
        }

        let inferredColor = GearColor.matchFromText(text)

        return InferenceResult(
            slot: slot,
            rarity: rarity,
            material: material,
            stats: stats,
            tempRange: tempRange,
            perks: perks,
            styles: styles,
            scenes: scenes,
            seasons: seasons,
            inferredColor: inferredColor
        )
    }

    private static func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }
}
