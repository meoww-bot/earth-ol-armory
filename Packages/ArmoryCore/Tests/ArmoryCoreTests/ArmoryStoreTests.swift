import XCTest
@testable import ArmoryCore

final class ArmoryStoreTests: XCTestCase {
    func testSaveLoadRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = tempDir.appendingPathComponent("test-armory.json")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ArmoryStore(fileURL: fileURL)
        let empty = store.load()
        XCTAssertTrue(empty.items.isEmpty)

        var updated = empty
        let sample = DemoData.starterInventory()[0]
        updated.items.append(sample)
        updated.savedLoadouts.append(SavedLoadout(
            name: "雨夜通勤战甲",
            scene: .rainyDay,
            itemIDsBySlot: [.shell: sample.id]
        ))
        try store.save(updated)

        let reloaded = store.load()
        XCTAssertEqual(reloaded.items.count, 1)
        XCTAssertEqual(reloaded.savedLoadouts.count, 1)
        XCTAssertEqual(reloaded.savedLoadouts[0].name, "雨夜通勤战甲")

        let summary = ArmoryStore.computeSummary(items: reloaded.items)
        XCTAssertEqual(summary.totalItems, 1)
        XCTAssertGreaterThan(summary.totalValueCNY, 1000)
        XCTAssertNotNil(summary.highestPowerItem)
    }
}
