import Foundation

/// 色彩搭配和谐度分析引擎（基于 HSV 色轮、中性色锚定与 60-30-10 原则）
public enum ColorHarmonyEngine {
    /// 计算两组色相之间的最小圆环夹角（0~180°）
    public static func hueDistance(_ h1: Double, _ h2: Double) -> Double {
        let diff = abs(h1 - h2).truncatingRemainder(dividingBy: 360)
        return min(diff, 360 - diff)
    }

    /// 评估整套出装的配色协调度
    public static func evaluate(items: [GearItem]) -> ColorHarmonyResult {
        let ordered = items.sorted { $0.slot.sortOrder < $1.slot.sortOrder }
        let swatches = ordered.map { $0.primaryColor }

        guard !ordered.isEmpty else {
            return ColorHarmonyResult(
                score: 0,
                paletteLabel: "暂无装备",
                ruleName: "空槽位",
                summary: "添加装备后即可生成色彩搭配分析。",
                swatches: []
            )
        }

        // 区分视觉主导色（外套/中层/下装/贴身）与点缀色（鞋/包/头/配件）
        let neutralItems = ordered.filter { $0.primaryColor.isNeutral }
        let chromaticItems = ordered.filter { !$0.primaryColor.isNeutral }
        let earthItems = ordered.filter { $0.primaryColor.family == .earth }

        let neutralRatio = Double(neutralItems.count) / Double(ordered.count)
        let uniqueFamilies = Set(ordered.map { $0.primaryColor.family })
        let chromaticFamilies = Set(chromaticItems.map { $0.primaryColor.family })

        var score = 78.0
        var warnings: [String] = []
        var paletteLabel = "平衡日常"
        var ruleName = "中性锚定"
        var summary = "主色与中性色比例均衡，整体视觉干净利落。"

        // 1. 全中性色（黑白灰）
        if chromaticItems.isEmpty {
            let darkCount = ordered.filter { $0.primaryColor.family == .neutralDark }.count
            let lightCount = ordered.filter { $0.primaryColor.family == .neutralLight }.count
            if darkCount > 0 && lightCount > 0 {
                score = 94
                paletteLabel = "黑白灰极简"
                ruleName = "高对比无彩系"
                summary = "深浅中性色形成干净层次，通勤与约会都极稳妥。"
            } else {
                score = 88
                paletteLabel = darkCount > 0 ? "曜石暗黑机能" : "云雾浅灰极简"
                ruleName = "纯中性统一"
                summary = darkCount > 0
                    ? "全黑/炭灰极具机能压迫感，可配一抹金属或亮色配件破局。"
                    : "整体柔和轻盈，防脏度略低，雨天出行注意泥水。"
            }
            return ColorHarmonyResult(score: score, paletteLabel: paletteLabel, ruleName: ruleName, summary: summary, warnings: warnings, swatches: swatches)
        }

        // 2. 检查"近黑 + 深藏青"容易显脏的小冲突
        let hasPureBlack = ordered.contains { $0.primaryColor.hsv.v < 0.19 && $0.primaryColor.hsv.s < 0.18 }
        let hasVeryDarkNavy = ordered.contains {
            $0.primaryColor.family == .blue && $0.primaryColor.hsv.v < 0.34 && $0.primaryColor.hsv.s >= 0.20
        }
        if hasPureBlack && hasVeryDarkNavy && ordered.count <= 4 {
            score -= 6
            warnings.append("纯黑与深藏青色差较近，室内光线下层次感可能减弱。")
        }

        // 3. 大地/山系配色加分
        let allEarthOrNeutral = ordered.allSatisfy { $0.primaryColor.isNeutral || $0.primaryColor.family == .earth }
        if allEarthOrNeutral && !earthItems.isEmpty {
            score = 95
            paletteLabel = "山系大地色"
            ruleName = "自然低饱和统一"
            summary = "卡其/橄榄/棕与中性色天然契合，极具户外 Gorpcore 质感。"
        } else if chromaticFamilies.count == 1 {
            // 4. 60-30-10 单一主彩色 + 中性色
            if neutralRatio >= 0.45 {
                score = 96
                paletteLabel = "一抹\(chromaticItems[0].primaryColor.family.displayName.replacingOccurrences(of: "系", with: ""))"
                ruleName = "60-30-10 单点提亮"
                summary = "中性色打底稳定大面积视觉，用单一彩度单品精准点睛。"
            } else {
                // 同色系叠穿（检查明度层次）
                let vals = chromaticItems.map { $0.primaryColor.hsv.v }
                let valueSpread = (vals.max() ?? 0) - (vals.min() ?? 0)
                if valueSpread >= 0.18 {
                    score = 92
                    paletteLabel = "同色系层次"
                    ruleName = "Monochrome 渐变"
                    summary = "同一色系通过深浅明度拉开层次，高级感十足。"
                } else {
                    score = 84
                    paletteLabel = "纯色套装"
                    ruleName = "同色一致"
                    summary = "同色系饱和与明度接近，建议借内搭或鞋履增加明暗对比。"
                }
            }
        } else if chromaticFamilies.count == 2 {
            let chromArray = chromaticItems.map { $0.primaryColor.hsv }
            let h1 = chromArray[0].h
            let secondColor = chromArray.first { hueDistance($0.h, h1) > 15 } ?? chromArray[0]
            let dist = hueDistance(h1, secondColor.h)

            if dist <= 55 {
                score = 91
                paletteLabel = "邻近色顺滑"
                ruleName = "Analogous 邻近搭配"
                summary = "两组彩度在色轮上相邻，过渡自然柔和，不易出错。"
            } else if dist >= 145 && dist <= 180 {
                // 互补色：中性色够多则高级，双高饱和则刺眼
                let bothHighSat = chromArray.allSatisfy { $0.s >= 0.55 }
                if neutralRatio >= 0.40 && !bothHighSat {
                    score = 89
                    paletteLabel = "撞色点睛"
                    ruleName = "互补色平衡"
                    summary = "互补色形成戏剧张力，由中性色缓冲后醒目又克制。"
                } else {
                    score = 68
                    paletteLabel = "高能撞色"
                    ruleName = "强互补碰撞"
                    summary = "两件高饱和互补色碰撞较强，日常穿着建议替换其一为黑/白/灰。"
                    warnings.append("双高饱和互补色对比过强，视觉重心分散。")
                }
            } else {
                score = neutralRatio >= 0.35 ? 84 : 74
                paletteLabel = "双色层次"
                ruleName = "双主彩对比"
                summary = "双色搭配具辨识度，保持鞋/裤低饱和可提升整体收束感。"
            }
        } else {
            // 3 种及以上彩色
            let highSatCount = chromaticItems.filter { $0.primaryColor.hsv.s >= 0.50 }.count
            if highSatCount >= 3 {
                score = 52
                paletteLabel = "色彩过载"
                ruleName = "多高饱和风险"
                summary = "超过三种高饱和彩度同时上身，容易显杂乱。"
                warnings.append("全身出现 \(chromaticFamilies.count) 个彩色系，建议精简至 1~2 个。")
            } else {
                score = 66
                paletteLabel = "复古混彩"
                ruleName = "多色低饱和"
                summary = "色彩较丰富，靠低饱和度勉强压住，适合街头/复古场景。"
                warnings.append("色系较多（\(uniqueFamilies.count) 类），可锁定一件核心单品重抽。")
            }
        }

        // 5. 高饱和红/绿并存警示
        let hasLoudRed = chromaticItems.contains { $0.primaryColor.family == .red && $0.primaryColor.hsv.s > 0.52 }
        let hasLoudGreen = chromaticItems.contains { $0.primaryColor.family == .green && $0.primaryColor.hsv.s > 0.52 }
        if hasLoudRed && hasLoudGreen {
            score -= 14
            warnings.append("高饱和红绿同时大面积出现，易触发“圣诞树”视觉冲突。")
        }

        // 6. 检查上下装深浅对比度（有层次通常更好看）
        if let top = ordered.first(where: { $0.slot == .shell || $0.slot == .mid || $0.slot == .base }),
           let bottom = ordered.first(where: { $0.slot == .bottom }) {
            let valueDiff = abs(top.primaryColor.hsv.v - bottom.primaryColor.hsv.v)
            if valueDiff >= 0.25 && valueDiff <= 0.72 {
                score += 2
            }
        }

        let clamped = min(100, max(20, score))
        return ColorHarmonyResult(
            score: clamped,
            paletteLabel: paletteLabel,
            ruleName: ruleName,
            summary: summary,
            warnings: warnings,
            swatches: swatches
        )
    }

    /// 快速评估单件候选装备加入已选套装后的配色得分
    public static func candidateColorScore(candidate: GearItem, existing: [GearItem]) -> Double {
        if existing.isEmpty {
            return candidate.primaryColor.isNeutral ? 90 : 84
        }
        return evaluate(items: existing + [candidate]).score
    }
}
