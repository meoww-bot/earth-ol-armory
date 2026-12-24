import XCTest
@testable import ArmoryCore

final class ColorHarmonyEngineTests: XCTestCase {
    func testEarthToneHarmonyScoresHigh() {
        let items = [
            GearItem(name: "外套", slot: .shell, primaryColor: GearColor(name: "军绿橄榄", hex: "#4F5A41")),
            GearItem(name: "裤子", slot: .bottom, primaryColor: GearColor(name: "荒漠卡其", hex: "#B59C78")),
            GearItem(name: "鞋", slot: .footwear, primaryColor: GearColor(name: "曜石黑", hex: "#1C1E22"))
        ]
        let result = ColorHarmonyEngine.evaluate(items: items)
        XCTAssertGreaterThanOrEqual(result.score, 90)
        XCTAssertEqual(result.paletteLabel, "山系大地色")
    }

    func testBlackWhiteMinimalScoresHigh() {
        let items = [
            GearItem(name: "硬壳", slot: .shell, primaryColor: GearColor(name: "曜石黑", hex: "#1C1E22")),
            GearItem(name: "T恤", slot: .base, primaryColor: GearColor(name: "冰川白", hex: "#ECEEF1")),
            GearItem(name: "鞋", slot: .footwear, primaryColor: GearColor(name: "雾影灰", hex: "#8B93A1"))
        ]
        let result = ColorHarmonyEngine.evaluate(items: items)
        XCTAssertGreaterThanOrEqual(result.score, 92)
        XCTAssertEqual(result.paletteLabel, "黑白灰极简")
    }

    func testLoudRedGreenClashPenalized() {
        let items = [
            GearItem(name: "红衣", slot: .shell, primaryColor: GearColor(name: "正红", hex: "#D91C1C")),
            GearItem(name: "绿裤", slot: .bottom, primaryColor: GearColor(name: "亮绿", hex: "#18B838")),
            GearItem(name: "黄鞋", slot: .footwear, primaryColor: GearColor(name: "柠檬黄", hex: "#EAB308")),
            GearItem(name: "紫帽", slot: .head, primaryColor: GearColor(name: "亮紫", hex: "#9333EA"))
        ]
        let result = ColorHarmonyEngine.evaluate(items: items)
        XCTAssertLessThan(result.score, 60)
        XCTAssertFalse(result.warnings.isEmpty)
    }

    func testSingleAccentOverNeutrals() {
        let items = [
            GearItem(name: "外套", slot: .shell, primaryColor: GearColor(name: "曜石黑", hex: "#1C1E22")),
            GearItem(name: "裤", slot: .bottom, primaryColor: GearColor(name: "炭岩灰", hex: "#434852")),
            GearItem(name: "帽", slot: .head, primaryColor: GearColor(name: "铁锈橙", hex: "#C25934")),
            GearItem(name: "鞋", slot: .footwear, primaryColor: GearColor(name: "曜石黑", hex: "#1C1E22"))
        ]
        let result = ColorHarmonyEngine.evaluate(items: items)
        XCTAssertGreaterThanOrEqual(result.score, 92)
    }

    func testArcteryxNearBlackIsNeutralDarkNotGreen() {
        let arcBlack = GearColor(name: "Black 曜石黑", hex: "#090E0D")
        XCTAssertEqual(arcBlack.family, .neutralDark)
        XCTAssertTrue(arcBlack.isNeutral)
    }
}
