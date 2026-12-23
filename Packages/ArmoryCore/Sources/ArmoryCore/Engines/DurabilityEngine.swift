import Foundation

/// 耐久衰减与养护回血引擎
public enum DurabilityEngine {
    /// 计算单次穿着带来的耐久损耗（返回正数表示扣除多少耐久点）
    public static func wearLoss(
        for item: GearItem,
        scene: OutfitScene,
        weather: WeatherCondition? = nil
    ) -> Double {
        let base = item.material.baseWearPerUse
        let weatherMultiplier = weather?.weatherWearMultiplier ?? 1.0
        let perkFactor = item.perks.reduce(1.0) { $0 * $1.wearReductionFactor }

        // 暴雨穿非防水装备（尤其是真皮/羊毛）损耗明显上升
        var mismatchPenalty = 1.0
        if let weather, weather.isWet && item.stats.waterproof < 45 {
            if item.material == .leather || item.material == .woolCashmere {
                mismatchPenalty = 1.9
            } else {
                mismatchPenalty = 1.25
            }
        }

        let loss = base * scene.wearMultiplier * weatherMultiplier * perkFactor * mismatchPenalty
        return min(8.0, max(0.1, (loss * 100).rounded() / 100))
    }

    /// 执行一次"穿着"：扣减耐久、累加穿着次数与脏污计数、追加穿着日志
    public static func recordWear(
        on item: inout GearItem,
        scene: OutfitScene,
        weather: WeatherSnapshot? = nil,
        date: Date = Date(),
        note: String = ""
    ) -> WearLogEntry {
        let loss = wearLoss(for: item, scene: scene, weather: weather?.condition)
        item.durability = max(0, item.durability - loss)
        item.wearCount += 1
        item.wearsSinceWash += 1
        item.lastWornDate = date
        if item.status == .ready {
            item.status = .equipped
        }

        let entry = WearLogEntry(
            date: date,
            scene: scene,
            temperatureC: weather?.apparentTempC,
            weatherCondition: weather?.condition,
            durabilityDelta: -loss,
            note: note
        )
        item.wearLogs.insert(entry, at: 0)
        return entry
    }

    /// 执行一次养护/维修/收纳/退役动作
    public static func applyMaintenance(
        on item: inout GearItem,
        action: MaintenanceAction,
        cost: Double = 0,
        note: String = "",
        date: Date = Date()
    ) -> MaintenanceLogEntry {
        let before = item.durability
        switch action {
        case .wash:
            let boost = min(item.maxDurability - item.durability, item.material.careRecoveryBoost * 0.45)
            item.durability = min(item.maxDurability, item.durability + boost)
            item.wearsSinceWash = 0
            item.lastWashedDate = date
            item.status = .ready
        case .dwrReproof:
            let boost = item.material.careRecoveryBoost + 4.0
            item.durability = min(item.maxDurability, item.durability + boost)
            item.wearsSinceWash = 0
            item.status = .ready
        case .repair:
            let missing = item.maxDurability - item.durability
            let restore = max(18.0, missing * 0.72)
            item.durability = min(item.maxDurability, item.durability + restore)
            item.status = .ready
        case .airOut:
            item.wearsSinceWash = max(0, item.wearsSinceWash - 1)
            if item.status == .equipped {
                item.status = .ready
            }
        case .store:
            item.status = .stored
        case .retrieve:
            item.status = .ready
        case .retire:
            item.status = .retired
        }

        let restored = max(0, item.durability - before)
        let entry = MaintenanceLogEntry(
            date: date,
            action: action,
            durabilityRestored: restored,
            cost: cost,
            note: note
        )
        item.maintenanceLogs.insert(entry, at: 0)
        return entry
    }

    /// 预估按当前频率还能穿多少次到达"受损阈值（20%）"
    public static func estimatedRemainingWears(for item: GearItem) -> Int {
        guard item.durabilityPercentage > 20 else { return 0 }
        let remainingPoints = item.durability - (item.maxDurability * 0.20)
        let typicalLoss = max(0.15, wearLoss(for: item, scene: item.scenes.first ?? .commute))
        return Int((remainingPoints / typicalLoss).rounded(.down))
    }

    /// 重置穿着记录（清空穿着日志与次数）
    public static func resetWearHistory(on item: inout GearItem) {
        item.wearLogs = []
        item.wearCount = 0
        item.lastWornDate = nil
        if item.status == .equipped {
            item.status = .ready
        }
    }

    /// 重置清洗记录（清零距上次清洗计数并移除清洗/拒水保养日志）
    public static func resetWashHistory(on item: inout GearItem) {
        item.wearsSinceWash = 0
        item.lastWashedDate = nil
        item.maintenanceLogs.removeAll { $0.action == .wash || $0.action == .dwrReproof }
        if item.status == .washing {
            item.status = .ready
        }
    }

    /// 重置全部记录并恢复满耐久
    public static func resetAllRecords(on item: inout GearItem) {
        resetWearHistory(on: &item)
        item.wearsSinceWash = 0
        item.lastWashedDate = nil
        item.maintenanceLogs = []
        item.durability = item.maxDurability
        if item.status == .washing || item.status == .repairing || item.status == .equipped {
            item.status = .ready
        }
    }
}
