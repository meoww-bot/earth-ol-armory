import XCTest
@testable import ArmoryCore

final class DurabilityEngineTests: XCTestCase {
    func testWearLossHigherInRainForLeather() {
        let leatherShoe = GearItem(
            name: "皮鞋",
            slot: .footwear,
            stats: GearStats(waterproof: 20),
            material: .leather
        )
        let dryLoss = DurabilityEngine.wearLoss(for: leatherShoe, scene: .commute, weather: .clear)
        let rainLoss = DurabilityEngine.wearLoss(for: leatherShoe, scene: .commute, weather: .rain)
        XCTAssertGreaterThan(rainLoss, dryLoss * 2.0)
    }

    func testCorduraReducesWearLoss() {
        let plain = GearItem(name: "普通包", slot: .bag, material: .syntheticShell, perks: [])
        let cordura = GearItem(name: "耐磨包", slot: .bag, material: .syntheticShell, perks: [.corduraArmor])
        let plainLoss = DurabilityEngine.wearLoss(for: plain, scene: .outdoor)
        let corduraLoss = DurabilityEngine.wearLoss(for: cordura, scene: .outdoor)
        XCTAssertLessThan(corduraLoss, plainLoss)
    }

    func testRecordWearAndMaintenanceLifecycle() {
        var jacket = GearItem(
            name: "Beta LT",
            brand: "Arc'teryx",
            slot: .shell,
            material: .goreTex,
            durability: 60,
            wearCount: 10,
            wearsSinceWash: 17,
            purchasePrice: 4000
        )
        let log = DurabilityEngine.recordWear(on: &jacket, scene: .rainyDay, weather: WeatherSnapshot.demo())
        XCTAssertEqual(jacket.wearCount, 11)
        XCTAssertEqual(jacket.wearsSinceWash, 18)
        XCTAssertTrue(jacket.needsWash)
        XCTAssertLessThan(jacket.durability, 60)
        XCTAssertLessThan(log.durabilityDelta, 0)
        XCTAssertEqual(jacket.wearLogs.count, 1)

        let beforeWash = jacket.durability
        let washLog = DurabilityEngine.applyMaintenance(on: &jacket, action: .wash, cost: 35)
        XCTAssertEqual(jacket.wearsSinceWash, 0)
        XCTAssertFalse(jacket.needsWash)
        XCTAssertGreaterThanOrEqual(jacket.durability, beforeWash)
        XCTAssertEqual(jacket.status, .ready)
        XCTAssertEqual(washLog.cost, 35)

        let beforeRepair = jacket.durability
        _ = DurabilityEngine.applyMaintenance(on: &jacket, action: .repair, cost: 200)
        XCTAssertGreaterThan(jacket.durability, beforeRepair)
        XCTAssertGreaterThan(jacket.totalInvestedCNY, 4200)
    }

    func testCostPerWearAndRemainingWears() {
        let item = GearItem(name: "Test", slot: .mid, material: .fleece, durability: 90, wearCount: 10, purchasePrice: 1000)
        XCTAssertEqual(item.costPerWearCNY, 100, accuracy: 0.01)
        XCTAssertGreaterThan(DurabilityEngine.estimatedRemainingWears(for: item), 100)
    }

    func testResetWearAndWashHistory() {
        var item = GearItem(name: "R1 Air", slot: .mid, material: .fleece, durability: 75, wearCount: 5, wearsSinceWash: 4)
        _ = DurabilityEngine.recordWear(on: &item, scene: .outdoor)
        _ = DurabilityEngine.applyMaintenance(on: &item, action: .wash)
        XCTAssertFalse(item.wearLogs.isEmpty)
        XCTAssertFalse(item.maintenanceLogs.isEmpty)

        DurabilityEngine.resetWearHistory(on: &item)
        XCTAssertEqual(item.wearCount, 0)
        XCTAssertTrue(item.wearLogs.isEmpty)

        DurabilityEngine.resetWashHistory(on: &item)
        XCTAssertEqual(item.wearsSinceWash, 0)
        XCTAssertTrue(item.maintenanceLogs.isEmpty)

        item.durability = 50
        DurabilityEngine.resetAllRecords(on: &item)
        XCTAssertEqual(item.durability, item.maxDurability)
    }
}
