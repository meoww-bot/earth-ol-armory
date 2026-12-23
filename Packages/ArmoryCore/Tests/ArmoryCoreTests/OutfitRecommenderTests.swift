import XCTest
@testable import ArmoryCore

final class OutfitRecommenderTests: XCTestCase {
    func testRainyAutumnPrefersWaterproofShellAndShoe() {
        let inventory = DemoData.starterInventory()
        let rainyWeather = WeatherSnapshot(
            cityName: "上海",
            temperatureC: 11,
            apparentTempC: 9,
            tempMinC: 7,
            tempMaxC: 14,
            humidityPercent: 85,
            windSpeedKmh: 26,
            precipitationMm: 4.5,
            precipitationProbability: 90,
            uvIndex: 1,
            condition: .rain
        )
        let recs = OutfitRecommender.recommend(
            inventory: inventory,
            request: OutfitRecommender.Request(weather: rainyWeather, scene: .commute)
        )
        XCTAssertFalse(recs.isEmpty)
        let top = recs[0]
        let byId = Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) })

        let shell = top.itemIDsBySlot[.shell].flatMap { byId[$0] }
        let shoe = top.itemIDsBySlot[.footwear].flatMap { byId[$0] }
        XCTAssertNotNil(shell)
        XCTAssertEqual(shell?.name, "Beta LT Jacket")
        XCTAssertEqual(shoe?.name, "XT-6 GTX")
        XCTAssertGreaterThan(top.breakdown.totalScore, 75)
    }

    func testFreezingWeatherPrefersDownJacketAndMidLayer() {
        let inventory = DemoData.starterInventory()
        let coldWeather = WeatherSnapshot(
            cityName: "哈尔滨",
            temperatureC: -8,
            apparentTempC: -12,
            tempMinC: -15,
            tempMaxC: -4,
            humidityPercent: 45,
            windSpeedKmh: 18,
            precipitationMm: 0,
            precipitationProbability: 5,
            uvIndex: 2,
            condition: .clear
        )
        let recs = OutfitRecommender.recommend(
            inventory: inventory,
            request: OutfitRecommender.Request(weather: coldWeather, scene: .commute)
        )
        XCTAssertFalse(recs.isEmpty)
        let byId = Dictionary(uniqueKeysWithValues: inventory.map { ($0.id, $0) })
        let top = recs[0]
        let shell = top.itemIDsBySlot[.shell].flatMap { byId[$0] }
        XCTAssertEqual(shell?.name, "Cerium Hoody")
        XCTAssertNotNil(top.itemIDsBySlot[.mid])
    }

    func testLockedSlotIsAlwaysRespected() {
        let inventory = DemoData.starterInventory()
        let gamma = inventory.first { $0.name.contains("Gamma Hoody") }!
        let recs = OutfitRecommender.recommend(
            inventory: inventory,
            request: OutfitRecommender.Request(
                weather: WeatherSnapshot.demo(),
                scene: .commute,
                lockedSlots: [.shell: gamma.id]
            )
        )
        XCTAssertFalse(recs.isEmpty)
        for rec in recs {
            XCTAssertEqual(rec.itemIDsBySlot[.shell], gamma.id)
        }
    }

    func testHotSummerSkipsShellAndMid() {
        let inventory = DemoData.starterInventory()
        let hot = WeatherSnapshot(
            cityName: "深圳",
            temperatureC: 31,
            apparentTempC: 34,
            tempMinC: 27,
            tempMaxC: 34,
            humidityPercent: 76,
            windSpeedKmh: 8,
            precipitationMm: 0,
            precipitationProbability: 5,
            uvIndex: 9,
            condition: .clear
        )
        let slots = OutfitRecommender.activeSlots(
            for: OutfitRecommender.Request(weather: hot, scene: .commute),
            inventory: inventory
        )
        XCTAssertFalse(slots.contains(.shell))
        XCTAssertFalse(slots.contains(.mid))
        XCTAssertTrue(slots.contains(.base))
        XCTAssertTrue(slots.contains(.bottom))
        XCTAssertTrue(slots.contains(.footwear))
    }
}
