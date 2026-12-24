import XCTest
@testable import ArmoryCore

final class CharacterProfileTests: XCTestCase {
    func testHeightWeightBuildScaling() {
        let slimFemale = CharacterProfile(gender: .female, heightCm: 162, weightKg: 48, build: .slim)
        let broadMale = CharacterProfile(gender: .male, heightCm: 188, weightKg: 90, build: .broad)

        XCTAssertLessThan(slimFemale.heightScale, broadMale.heightScale)
        XCTAssertLessThan(slimFemale.torsoWidthScale, broadMale.torsoWidthScale)
        XCTAssertLessThan(slimFemale.shoulderScale, broadMale.shoulderScale)
        XCTAssertEqual(broadMale.compactSpecText, "188cm · 90kg")
    }

    func testTryOnCacheKeyDeterministic() {
        let profile = CharacterProfile(gender: .male, heightCm: 178, weightKg: 70, build: .athletic)
        let item = GearItem(name: "Gamma MX", slot: .shell, primaryColor: GearColor(name: "Black Sapphire II", hex: "#2A3137"))
        let k1 = AITryOnService.cacheKey(profile: profile, items: [item])
        let k2 = AITryOnService.cacheKey(profile: profile, items: [item])
        XCTAssertEqual(k1, k2)
        XCTAssertTrue(k1.hasSuffix(".jpg"))
    }
}
