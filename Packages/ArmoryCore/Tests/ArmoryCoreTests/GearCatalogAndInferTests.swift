import XCTest
@testable import ArmoryCore

final class GearCatalogAndInferTests: XCTestCase {
    func testCatalogSearchByChineseAndEnglish() {
        let results1 = GearCatalogService.search(query: "始祖鸟 硬壳")
        XCTAssertFalse(results1.isEmpty)
        XCTAssertTrue(results1.contains { $0.id == "arcteryx-beta-lt" })

        let results2 = GearCatalogService.search(query: "xt-6")
        XCTAssertEqual(results2.first?.id, "salomon-xt6-gtx")

        let shells = GearCatalogService.search(query: "", slot: .shell)
        XCTAssertTrue(shells.allSatisfy { $0.slot == .shell })

        // 所有内置百科装备均应有离线内置图与有效图片链接，并包含新加入的 Patagonia R1 Air / R2 TechFace / Gamma MX / Solano 暗雾灰
        XCTAssertTrue(GearCatalogService.allEntries.allSatisfy { !($0.bundledImageName ?? "").isEmpty })
        XCTAssertTrue(GearCatalogService.allEntries.allSatisfy { ($0.imageURL ?? "").hasPrefix("https://") })
        XCTAssertFalse(GearCatalogService.search(query: "R1 Air").isEmpty)
        XCTAssertFalse(GearCatalogService.search(query: "R2 TechFace").isEmpty)
        XCTAssertFalse(GearCatalogService.search(query: "Gamma MX").isEmpty)
        let solano = GearCatalogService.allEntries.first { $0.id == "arcteryx-solano-down-hoody" }
        XCTAssertTrue(solano?.defaultColors.contains { $0.name.contains("暗雾灰") } == true)
    }

    func testAttributeInferrerGoreTexAndDown() {
        let gtx = AttributeInferrer.infer(from: "Arc'teryx Alpha SV 3L GORE-TEX Jacket", priceCNY: 6800)
        XCTAssertEqual(gtx.slot, .shell)
        XCTAssertEqual(gtx.material, .goreTex)
        XCTAssertEqual(gtx.rarity, .legendary)
        XCTAssertGreaterThanOrEqual(gtx.stats.waterproof, 90)
        XCTAssertTrue(gtx.perks.contains(.seamTaped))

        let down = AttributeInferrer.infer(from: "850FP 鹅绒 羽绒服 藏青", priceCNY: 2500)
        XCTAssertEqual(down.slot, .shell)
        XCTAssertEqual(down.material, .down)
        XCTAssertLessThan(down.tempRange.minC, -10)
        XCTAssertEqual(down.inferredColor?.name, "海魂藏青")
    }
}
