import Foundation

/// 单小时天气简报
public struct HourlyWeatherPoint: Codable, Equatable, Identifiable, Sendable {
    public var id: String { timeLabel }
    public var timeLabel: String
    public var temperatureC: Double
    public var precipitationProbability: Int
    public var condition: WeatherCondition

    public init(timeLabel: String, temperatureC: Double, precipitationProbability: Int, condition: WeatherCondition) {
        self.timeLabel = timeLabel
        self.temperatureC = temperatureC
        self.precipitationProbability = precipitationProbability
        self.condition = condition
    }
}

/// 实时天气快照
public struct WeatherSnapshot: Codable, Equatable, Sendable {
    public var cityName: String
    public var latitude: Double
    public var longitude: Double
    public var temperatureC: Double
    public var apparentTempC: Double
    public var tempMinC: Double
    public var tempMaxC: Double
    public var humidityPercent: Int
    public var windSpeedKmh: Double
    public var precipitationMm: Double
    public var precipitationProbability: Int
    public var uvIndex: Double
    public var condition: WeatherCondition
    public var isDaytime: Bool
    public var fetchedAt: Date
    public var isFallback: Bool
    public var hourly: [HourlyWeatherPoint]

    public init(
        cityName: String,
        latitude: Double = 31.2304,
        longitude: Double = 121.4737,
        temperatureC: Double,
        apparentTempC: Double? = nil,
        tempMinC: Double? = nil,
        tempMaxC: Double? = nil,
        humidityPercent: Int = 55,
        windSpeedKmh: Double = 12,
        precipitationMm: Double = 0,
        precipitationProbability: Int = 10,
        uvIndex: Double = 3,
        condition: WeatherCondition = .partlyCloudy,
        isDaytime: Bool = true,
        fetchedAt: Date = Date(),
        isFallback: Bool = false,
        hourly: [HourlyWeatherPoint] = []
    ) {
        self.cityName = cityName
        self.latitude = latitude
        self.longitude = longitude
        self.temperatureC = temperatureC
        self.apparentTempC = apparentTempC ?? temperatureC
        self.tempMinC = tempMinC ?? (temperatureC - 4)
        self.tempMaxC = tempMaxC ?? (temperatureC + 4)
        self.humidityPercent = humidityPercent
        self.windSpeedKmh = windSpeedKmh
        self.precipitationMm = precipitationMm
        self.precipitationProbability = precipitationProbability
        self.uvIndex = uvIndex
        self.condition = condition
        self.isDaytime = isDaytime
        self.fetchedAt = fetchedAt
        self.isFallback = isFallback
        self.hourly = hourly
    }

    /// 昼夜温差（超过 8°C 建议洋葱叠穿）
    public var diurnalRangeC: Double {
        max(0, tempMaxC - tempMinC)
    }

    public var isRainy: Bool {
        condition.isWet || precipitationProbability >= 45 || precipitationMm >= 0.4
    }

    public var isWindy: Bool {
        windSpeedKmh >= 24 || condition == .windy
    }

    public var isHumid: Bool {
        humidityPercent >= 72
    }

    public var isHighUV: Bool {
        uvIndex >= 6
    }

    /// RPG 化天气风险词条
    public var environmentTags: [String] {
        var tags: [String] = []
        if apparentTempC <= 0 { tags.append("冰冻预警") }
        else if apparentTempC <= 8 { tags.append("寒意显著") }
        else if apparentTempC >= 30 { tags.append("高温炙烤") }
        if condition == .heavyRain || condition == .thunderstorm { tags.append("暴雨突袭") }
        else if isRainy { tags.append("降雨风险 \(precipitationProbability)%") }
        if isWindy { tags.append("强风 \(Int(windSpeedKmh.rounded())) km/h") }
        if isHumid && apparentTempC >= 20 { tags.append("湿热闷蒸") }
        if diurnalRangeC >= 8 { tags.append("温差 \(Int(diurnalRangeC.rounded()))°C · 宜叠穿") }
        if isHighUV { tags.append("高紫外线 UV \(Int(uvIndex.rounded()))") }
        if tags.isEmpty { tags.append("体感舒适 · 黄金出装窗") }
        return tags
    }

    /// 离线 / 演示默认天气（上海秋日小雨微风，完美展示多层叠穿与防水推荐）
    public static func demo(cityName: String = "上海 · 演示天气") -> WeatherSnapshot {
        WeatherSnapshot(
            cityName: cityName,
            latitude: 31.2304,
            longitude: 121.4737,
            temperatureC: 11,
            apparentTempC: 8.5,
            tempMinC: 7,
            tempMaxC: 15,
            humidityPercent: 78,
            windSpeedKmh: 21,
            precipitationMm: 1.8,
            precipitationProbability: 65,
            uvIndex: 2,
            condition: .drizzle,
            isDaytime: true,
            fetchedAt: Date(),
            isFallback: true,
            hourly: [
                HourlyWeatherPoint(timeLabel: "现在", temperatureC: 11, precipitationProbability: 65, condition: .drizzle),
                HourlyWeatherPoint(timeLabel: "2h", temperatureC: 13, precipitationProbability: 55, condition: .rain),
                HourlyWeatherPoint(timeLabel: "4h", temperatureC: 14, precipitationProbability: 35, condition: .overcast),
                HourlyWeatherPoint(timeLabel: "6h", temperatureC: 12, precipitationProbability: 20, condition: .partlyCloudy),
                HourlyWeatherPoint(timeLabel: "8h", temperatureC: 9, precipitationProbability: 15, condition: .clear)
            ]
        )
    }
}

/// 城市搜索候选
public struct CitySearchResult: Codable, Equatable, Identifiable, Sendable {
    public var id: String { "\(name)-\(latitude)-\(longitude)" }
    public var name: String
    public var region: String
    public var country: String
    public var latitude: Double
    public var longitude: Double

    public var displayName: String {
        [name, region, country].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
