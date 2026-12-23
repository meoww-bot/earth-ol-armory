import XCTest
@testable import ArmoryCore

final class ArmoryStoreTests: XCTestCase {
    func testSaveLoadRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = tempDir.appendingPathComponent("test-armory.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ArmoryStore(fileURL: fileURL)
        let initial = store.load(seedDemoIfMissing: true)
        XCTAssertFalse(initial.items.isEmpty)

        var updated = initial
        updated.savedLoadouts.append(SavedLoadout(
            name: "雨夜通勤战甲",
            scene: .rainyDay,
            itemIDsBySlot: [.shell: initial.items[0].id]
        ))
        try store.save(updated)

        let reloaded = store.load(seedDemoIfMissing: false)
        XCTAssertEqual(reloaded.items.count, initial.items.count)
        XCTAssertEqual(reloaded.savedLoadouts.count, 1)
        XCTAssertEqual(reloaded.savedLoadouts[0].name, "雨夜通勤战甲")

        let summary = ArmoryStore.computeSummary(items: reloaded.items)
        XCTAssertEqual(summary.totalItems, initial.items.count)
        XCTAssertGreaterThan(summary.totalValueCNY, 10000)
        XCTAssertNotNil(summary.bestValueItem)
        XCTAssertNotNil(summary.highestPowerItem)
    }
}
