import Foundation

/// 智能出装推荐引擎（结合天气温差、三层叠穿热阻、六维属性、配色和谐、耐久健康与槽位锁定）
public enum OutfitRecommender {
    public struct Request: Sendable {
        public var weather: WeatherSnapshot
        public var scene: OutfitScene
        public var lockedSlots: [GearSlot: UUID]
        public var preferredStyle: GearStyle?
        public var includeAccessories: Bool
        public var excludeNeedsWash: Bool
        public var seed: Int

        public init(
            weather: WeatherSnapshot,
            scene: OutfitScene = .commute,
            lockedSlots: [GearSlot: UUID] = [:],
            preferredStyle: GearStyle? = nil,
            includeAccessories: Bool = true,
            excludeNeedsWash: Bool = false,
            seed: Int = 0
        ) {
            self.weather = weather
            self.scene = scene
            self.lockedSlots = lockedSlots
            self.preferredStyle = preferredStyle
            self.includeAccessories = includeAccessories
            self.excludeNeedsWash = excludeNeedsWash
            self.seed = seed
        }
    }

    /// 计算当前天气与场景下推荐的有效体感目标温度
    public static func targetTempC(weather: WeatherSnapshot, scene: OutfitScene) -> Double {
        let windPenalty = weather.windSpeedKmh >= 20 ? min(4.0, (weather.windSpeedKmh - 16) * 0.14) : 0
        let rainPenalty = weather.isRainy ? 1.0 : 0
        return weather.apparentTempC - windPenalty - rainPenalty - scene.activityTempOffsetC
    }

    /// 估算一套穿搭的等效舒适温区（基于 CLO 热阻叠加原理）
    public static func comfortEnvelope(for items: [GearItem]) -> (minC: Double, maxC: Double, totalCLO: Double) {
        let totalCLO = items.reduce(0.0) { $0 + $1.estimatedCLO }
        let shellWind = items.first(where: { $0.slot == .shell })?.stats.windproof ?? 0
        let windBonus = Double(shellWind) / 100.0 * 3.0
        // 典型热舒适关系：每 +1.0 CLO 大约向下拓展 ~10.5°C 舒适温度
        let idealCenter = 29.0 - totalCLO * 10.2 - windBonus * 0.5
        let halfSpan = 4.2 + min(4.0, totalCLO * 1.4) + windBonus * 0.35
        return (idealCenter - halfSpan, idealCenter + halfSpan, totalCLO)
    }

    /// 决定该天气需要激活哪些装备槽位
    public static func activeSlots(for request: Request, inventory: [GearItem]) -> [GearSlot] {
        let target = targetTempC(weather: request.weather, scene: request.scene)
        var slots: [GearSlot] = [.base, .bottom, .footwear]

        let hasShell = inventory.contains { $0.slot == .shell && isUsable($0, excludeNeedsWash: request.excludeNeedsWash) }
        let hasMid = inventory.contains { $0.slot == .mid && isUsable($0, excludeNeedsWash: request.excludeNeedsWash) }
        let hasBag = inventory.contains { $0.slot == .bag && isUsable($0, excludeNeedsWash: request.excludeNeedsWash) }
        let hasHead = inventory.contains { $0.slot == .head && isUsable($0, excludeNeedsWash: request.excludeNeedsWash) }
        let hasAcc = inventory.contains { $0.slot == .accessory && isUsable($0, excludeNeedsWash: request.excludeNeedsWash) }

        let needShell = target <= 19 || request.weather.isRainy || request.weather.isWindy || request.weather.diurnalRangeC >= 9
        let needMid = target <= 14 || (target <= 17 && request.weather.tempMinC <= 11)

        if hasMid && needMid { slots.append(.mid) }
        if hasShell && needShell { slots.append(.shell) }

        if request.includeAccessories {
            if hasBag && (request.scene == .commute || request.scene == .outdoor || request.scene == .travel || request.scene == .business) {
                slots.append(.bag)
            }
            if hasHead && (target <= 6 || request.weather.isHighUV || request.weather.isRainy) {
                slots.append(.head)
            }
            if hasAcc && (target <= 5 || request.scene == .date || request.scene == .business || request.weather.isHighUV) {
                slots.append(.accessory)
            }
        }

        // 确保被用户锁定的槽位一定会参与出装
        for lockedSlot in request.lockedSlots.keys where !slots.contains(lockedSlot) {
            slots.append(lockedSlot)
        }

        return slots.sorted { $0.sortOrder < $1.sortOrder }
    }

    /// 生成 Top-N 智能出装方案
    public static func recommend(
        inventory: [GearItem],
        request: Request,
        count: Int = 3
    ) -> [OutfitRecommendation] {
        let usable = inventory.filter { isUsable($0, excludeNeedsWash: request.excludeNeedsWash) }
        let byId = Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) })
        let slots = activeSlots(for: request, inventory: inventory)
        let target = targetTempC(weather: request.weather, scene: request.scene)

        // 构建每个槽位的候选池（按单件天气/场景适配分排序）
        var pools: [GearSlot: [GearItem]] = [:]
        for slot in slots {
            if let lockedId = request.lockedSlots[slot], let lockedItem = byId[lockedId] {
                pools[slot] = [lockedItem]
                continue
            }
            let candidates = usable
                .filter { $0.slot == slot }
                .sorted { lhs, rhs in
                    singleItemScore(lhs, target: target, request: request) >
                    singleItemScore(rhs, target: target, request: request)
                }
            if !candidates.isEmpty {
                pools[slot] = Array(candidates.prefix(slot.isCoreSlot || slot == .shell || slot == .mid ? 4 : 3))
            }
        }

        let orderedActiveSlots = slots.filter { !(pools[$0]?.isEmpty ?? true) }
        guard !orderedActiveSlots.isEmpty else { return [] }

        // 使用贪心 + 束搜索（Beam Search）高效寻找最佳组合，防止组合爆炸
        struct Partial {
            var items: [GearItem]
            var approxScore: Double
        }

        // 把核心槽位放前面便于配色与温区先收敛
        let searchOrder = orderedActiveSlots.sorted { a, b in
            let priority: (GearSlot) -> Int = { slot in
                switch slot {
                case .shell: return 0
                case .bottom: return 1
                case .mid: return 2
                case .base: return 3
                case .footwear: return 4
                case .bag: return 5
                case .head: return 6
                case .accessory: return 7
                }
            }
            return priority(a) < priority(b)
        }

        var beams: [Partial] = [Partial(items: [], approxScore: 0)]
        let beamWidth = 28

        for slot in searchOrder {
            guard let candidates = pools[slot] else { continue }
            var nextBeams: [Partial] = []
            for beam in beams {
                for item in candidates {
                    let nextItems = beam.items + [item]
                    let colorScore = ColorHarmonyEngine.candidateColorScore(candidate: item, existing: beam.items)
                    let itemFit = singleItemScore(item, target: target, request: request)
                    let total = beam.approxScore + itemFit * 0.72 + colorScore * 0.28
                    nextBeams.append(Partial(items: nextItems, approxScore: total))
                }
            }
            beams = nextBeams
                .sorted { $0.approxScore > $1.approxScore }
                .prefix(beamWidth)
                .map { $0 }
        }

        // 对束搜索结果做完整精确评分
        var evaluated: [OutfitRecommendation] = beams.map { beam in
            buildRecommendation(items: beam.items, request: request, target: target)
        }
        evaluated.sort { $0.breakdown.totalScore > $1.breakdown.totalScore }

        // 按 seed 旋转起始偏移并保证方案差异化（至少 1 件核心单品不同）
        var picked: [OutfitRecommendation] = []
        let startIndex = evaluated.isEmpty ? 0 : (abs(request.seed) % min(evaluated.count, 5))
        let rotated = Array(evaluated.dropFirst(startIndex)) + Array(evaluated.prefix(startIndex))

        for candidate in rotated {
            if picked.count >= count { break }
            let isTooSimilar = picked.contains { existing in
                let a = Set(existing.itemIDsBySlot.values)
                let b = Set(candidate.itemIDsBySlot.values)
                return a == b || a.symmetricDifference(b).count <= 1 && existing.itemIDsBySlot.count >= 4
            }
            if !isTooSimilar {
                picked.append(candidate)
            }
        }

        if picked.isEmpty, let first = evaluated.first {
            picked = [first]
        }

        // 赋予 RPG 套装名称
        let titles = ["主力推荐", "备选 · 稳健", "备选 · 风格"]
        for i in picked.indices {
            let base = i < titles.count ? titles[i] : "备选方案 \(i + 1)"
            picked[i].title = "\(base) · \(picked[i].harmony.paletteLabel)"
        }

        return picked
    }

    /// 针对当前手动编辑/锁定中的套装，重新计算完整评分、配色与建议
    public static func evaluateSelection(
        items: [GearItem],
        weather: WeatherSnapshot,
        scene: OutfitScene,
        preferredStyle: GearStyle? = nil
    ) -> OutfitRecommendation {
        let req = Request(weather: weather, scene: scene, preferredStyle: preferredStyle)
        let target = targetTempC(weather: weather, scene: scene)
        var rec = buildRecommendation(items: items, request: req, target: target)
        rec.title = "当前搭配 · \(rec.harmony.paletteLabel)"
        return rec
    }

    // MARK: - 内部评分逻辑

    private static func isUsable(_ item: GearItem, excludeNeedsWash: Bool) -> Bool {
        guard item.status.canEquip else { return false }
        if excludeNeedsWash && item.needsWash { return false }
        return true
    }

    private static func singleItemScore(_ item: GearItem, target: Double, request: Request) -> Double {
        let weather = request.weather
        var score = 70.0

        // 温区匹配
        let delta = abs(item.tempRange.signedDelta(from: target))
        if delta == 0 {
            score += 18
        } else {
            score -= min(42, delta * 3.2)
        }

        // 雨天防水加减分
        if weather.isRainy {
            if item.slot == .shell || item.slot == .footwear {
                if item.stats.waterproof >= 80 { score += 22 }
                else if item.stats.waterproof >= 50 { score += 10 }
                else if item.material == .leather || item.material == .down { score -= 24 }
                else { score -= 12 }
            }
        } else if target >= 24 && item.stats.waterproof >= 80 && item.stats.breathability < 68 {
            // 大晴天高温穿硬壳会闷热
            score -= 16
        }

        // 大风防风加分
        if weather.isWindy && (item.slot == .shell || item.slot == .mid) {
            score += Double(item.stats.windproof - 40) * 0.25
        }

        // 湿热天气透气加分
        if weather.isHumid && target >= 20 {
            score += Double(item.stats.breathability - 50) * 0.30
            if item.perks.contains(.pitZips) { score += 6 }
        }

        // 场景与风格契合
        if item.scenes.contains(request.scene) {
            score += 12
        } else {
            score -= 6
        }
        if let preferredStyle = request.preferredStyle, item.styles.contains(preferredStyle) {
            score += 10
        }

        // 耐久健康与脏污惩罚
        if item.durabilityPercentage < 20 { score -= 30 }
        else if item.durabilityPercentage < 40 { score -= 14 }
        else if item.durabilityPercentage >= 85 { score += 4 }

        if item.needsWash { score -= 8 }

        // 高百搭性微加分
        score += Double(item.stats.versatility - 60) * 0.15

        return min(100, max(5, score))
    }

    private static func buildRecommendation(
        items: [GearItem],
        request: Request,
        target: Double
    ) -> OutfitRecommendation {
        let ordered = items.sorted { $0.slot.sortOrder < $1.slot.sortOrder }
        let dict = Dictionary(uniqueKeysWithValues: ordered.map { ($0.slot, $0.id) })
        let envelope = comfortEnvelope(for: ordered)
        let harmony = ColorHarmonyEngine.evaluate(items: ordered)

        // 1. 天气匹配总分
        var weatherScore = 88.0
        if target < envelope.minC {
            weatherScore -= min(48, (envelope.minC - target) * 5.2)
        } else if target > envelope.maxC {
            weatherScore -= min(48, (target - envelope.maxC) * 4.8)
        } else {
            let center = (envelope.minC + envelope.maxC) / 2.0
            weatherScore = 97.0 - abs(target - center) * 1.1
        }

        var reasons: [String] = []
        var warnings: [String] = harmony.warnings

        let shell = ordered.first { $0.slot == .shell }
        let footwear = ordered.first { $0.slot == .footwear }

        if request.weather.isRainy {
            let bestWP = max(shell?.stats.waterproof ?? 0, footwear?.stats.waterproof ?? 0)
            if (shell?.stats.waterproof ?? 0) >= 80 {
                weatherScore += 8
                reasons.append("配备 \(shell!.brand.isEmpty ? shell!.name : shell!.name) 高防水外壳抵御降水")
            } else if bestWP >= 50 {
                weatherScore += 2
                warnings.append("当前外壳防水偏轻度，若转中大雨建议携带雨伞。")
            } else {
                weatherScore -= 18
                warnings.append("降雨概率 \(request.weather.precipitationProbability)%，当前套装缺乏防水外壳。")
            }
            if let shoe = footwear {
                if shoe.stats.waterproof >= 80 {
                    weatherScore += 6
                    reasons.append("配备 \(shoe.name) 防水鞋履应对湿滑降雨")
                } else if shoe.stats.waterproof < 60 {
                    weatherScore -= 12
                    if shoe.material == .leather {
                        warnings.append("\(shoe.name) 为皮革材质，淋雨易加剧耐久损耗。")
                    } else {
                        warnings.append("\(shoe.name) 防水等级较低，雨天建议改用防水鞋履。")
                    }
                }
            }
        }

        if request.weather.isWindy {
            let wind = shell?.stats.windproof ?? ordered.map(\.stats.windproof).max() ?? 0
            if wind >= 80 {
                weatherScore += 5
                reasons.append("高防风外壳阻隔 \(Int(request.weather.windSpeedKmh.rounded())) km/h 强风")
            } else {
                weatherScore -= 10
                warnings.append("今日风力偏强，建议外搭防风层避免风寒。")
            }
        }

        if request.weather.diurnalRangeC >= 8 && ordered.contains(where: { $0.slot == .shell }) && ordered.contains(where: { $0.slot == .mid }) {
            reasons.append("昼夜温差 \(Int(request.weather.diurnalRangeC.rounded()))°C，三层洋葱叠穿便于随温度脱卸")
        }

        if envelope.minC <= target && target <= envelope.maxC {
            reasons.append("套装热阻 \(String(format: "%.1f", envelope.totalCLO)) CLO，精准覆盖目标体感 \(Int(target.rounded()))°C")
        } else if target < envelope.minC {
            warnings.append("套装保暖略显不足（覆盖下限 \(Int(envelope.minC.rounded()))°C，目标 \(Int(target.rounded()))°C）。")
        } else if target > envelope.maxC {
            warnings.append("套装可能偏热（覆盖上限 \(Int(envelope.maxC.rounded()))°C，目标 \(Int(target.rounded()))°C）。")
        }

        // 2. 场景与风格得分
        let sceneMatches = ordered.filter { $0.scenes.contains(request.scene) }.count
        var sceneFit = ordered.isEmpty ? 0 : (Double(sceneMatches) / Double(ordered.count)) * 88.0 + 12.0
        if let preferred = request.preferredStyle {
            let styleHits = ordered.filter { $0.styles.contains(preferred) }.count
            sceneFit = sceneFit * 0.72 + (Double(styleHits) / Double(max(1, ordered.count))) * 28.0
        }

        // 3. 耐久健康分
        let avgDurability = ordered.isEmpty ? 0 : ordered.reduce(0.0) { $0 + $1.durabilityPercentage } / Double(ordered.count)
        let criticalItems = ordered.filter { $0.durabilityPercentage < 40 }
        if !criticalItems.isEmpty {
            warnings.append("\(criticalItems.map(\.name).joined(separator: "、")) 耐久偏低，出行前建议检查保养。")
        }
        let dirtyItems = ordered.filter(\.needsWash)
        if !dirtyItems.isEmpty {
            warnings.append("\(dirtyItems.map(\.name).joined(separator: "、")) 已到建议清洗周期。")
        }

        reasons.append("\(harmony.paletteLabel)：\(harmony.ruleName)（\(Int(harmony.score.rounded())) 分）")

        let clampedWeather = min(100, max(10, weatherScore))
        let clampedScene = min(100, max(10, sceneFit))
        let clampedDurability = min(100, max(10, avgDurability))

        let total = clampedWeather * 0.42 + harmony.score * 0.28 + clampedScene * 0.18 + clampedDurability * 0.12

        let breakdown = OutfitScoreBreakdown(
            totalScore: min(100, max(0, total)),
            weatherMatch: clampedWeather,
            colorHarmony: harmony.score,
            sceneFit: clampedScene,
            durabilityHealth: clampedDurability,
            estimatedTempMinC: envelope.minC,
            estimatedTempMaxC: envelope.maxC,
            totalCLO: envelope.totalCLO,
            totalWeightGrams: ordered.reduce(0) { $0 + ($1.weightGrams ?? 0) },
            totalPowerScore: ordered.reduce(0) { $0 + $1.powerScore },
            totalValueCNY: ordered.reduce(0) { $0 + $1.priceInCNY }
        )

        return OutfitRecommendation(
            title: harmony.paletteLabel,
            scene: request.scene,
            itemIDsBySlot: dict,
            breakdown: breakdown,
            harmony: harmony,
            reasons: reasons,
            warnings: warnings
        )
    }
}
