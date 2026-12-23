import Foundation

/// 天气服务（接入免 Key 的 Open-Meteo 实时天气与城市地理编码 API）
public final class WeatherService: @unchecked Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - Open-Meteo DTO

    private struct OpenMeteoForecastResponse: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let apparent_temperature: Double
            let relative_humidity_2m: Int
            let precipitation: Double
            let weather_code: Int
            let wind_speed_10m: Double
            let is_day: Int
        }
        struct Daily: Decodable {
            let temperature_2m_max: [Double]
            let temperature_2m_min: [Double]
            let precipitation_probability_max: [Int]?
            let uv_index_max: [Double]?
        }
        struct Hourly: Decodable {
            let time: [String]
            let temperature_2m: [Double]
            let precipitation_probability: [Int]?
            let weather_code: [Int]
        }
        let current: Current
        let daily: Daily
        let hourly: Hourly?
    }

    private struct OpenMeteoGeoResponse: Decodable {
        struct Item: Decodable {
            let name: String
            let admin1: String?
            let country: String?
            let latitude: Double
            let longitude: Double
        }
        let results: [Item]?
    }

    /// 根据经纬度拉取实时天气
    public func fetchWeather(latitude: Double, longitude: Double, cityName: String) async throws -> WeatherSnapshot {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,precipitation,weather_code,wind_speed_10m,is_day"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min,precipitation_probability_max,uv_index_max"),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code"),
            URLQueryItem(name: "forecast_days", value: "2"),
            URLQueryItem(name: "timezone", value: "auto")
        ]

        guard let url = components.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("EarthOLArmory/1.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let decoded = try JSONDecoder().decode(OpenMeteoForecastResponse.self, from: data)
        let condition = WeatherCondition.fromWMOCode(decoded.current.weather_code, windSpeedKmh: decoded.current.wind_speed_10m)

        // 抓取未来 12 小时内每 2 小时采样
        var hourlyPoints: [HourlyWeatherPoint] = []
        if let hourly = decoded.hourly {
            let count = min(hourly.time.count, hourly.temperature_2m.count, hourly.weather_code.count)
            let hourFmt = ISO8601DateFormatter()
            hourFmt.formatOptions = [.withFullDate, .withTime, .withDashSeparatorInDate, .withColonSeparatorInTime]
            let now = Date()
            var startIdx = 0
            for idx in 0..<count {
                let rawTime = hourly.time[idx]
                if rawTime.count >= 13, let hourDate = hourFmt.date(from: rawTime + ":00Z") {
                    if hourDate >= now { startIdx = idx; break }
                }
            }
            let stepIndices = stride(from: startIdx, to: min(count, startIdx + 12), by: 2)
            for (offset, idx) in stepIndices.enumerated() {
                let timeStr = offset == 0 ? "现在" : String(hourly.time[idx].suffix(5))
                let prob = hourly.precipitation_probability.flatMap { idx < $0.count ? $0[idx] : nil } ?? 0
                let cond = WeatherCondition.fromWMOCode(hourly.weather_code[idx])
                hourlyPoints.append(HourlyWeatherPoint(
                    timeLabel: timeStr,
                    temperatureC: hourly.temperature_2m[idx],
                    precipitationProbability: prob,
                    condition: cond
                ))
            }
        }

        return WeatherSnapshot(
            cityName: cityName,
            latitude: latitude,
            longitude: longitude,
            temperatureC: decoded.current.temperature_2m,
            apparentTempC: decoded.current.apparent_temperature,
            tempMinC: decoded.daily.temperature_2m_min.first ?? (decoded.current.temperature_2m - 4),
            tempMaxC: decoded.daily.temperature_2m_max.first ?? (decoded.current.temperature_2m + 4),
            humidityPercent: decoded.current.relative_humidity_2m,
            windSpeedKmh: decoded.current.wind_speed_10m,
            precipitationMm: decoded.current.precipitation,
            precipitationProbability: decoded.daily.precipitation_probability_max?.first ?? 0,
            uvIndex: decoded.daily.uv_index_max?.first ?? 0,
            condition: condition,
            isDaytime: decoded.current.is_day == 1,
            fetchedAt: Date(),
            isFallback: false,
            hourly: hourlyPoints
        )
    }

    /// 按关键词搜索全球城市（中英文均可）
    public func searchCities(query: String) async throws -> [CitySearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: trimmed),
            URLQueryItem(name: "count", value: "8"),
            URLQueryItem(name: "language", value: "zh"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components.url else { return [] }

        let (data, _) = try await session.data(from: url)
        let decoded = try JSONDecoder().decode(OpenMeteoGeoResponse.self, from: data)
        return (decoded.results ?? []).map {
            CitySearchResult(
                name: $0.name,
                region: $0.admin1 ?? "",
                country: $0.country ?? "",
                latitude: $0.latitude,
                longitude: $0.longitude
            )
        }
    }

    /// 常见国内城市快捷切换表（离线也可用）
    public static let quickCities: [CitySearchResult] = [
        CitySearchResult(name: "上海", region: "上海市", country: "中国", latitude: 31.2304, longitude: 121.4737),
        CitySearchResult(name: "北京", region: "北京市", country: "中国", latitude: 39.9042, longitude: 116.4074),
        CitySearchResult(name: "杭州", region: "浙江省", country: "中国", latitude: 30.2741, longitude: 120.1551),
        CitySearchResult(name: "深圳", region: "广东省", country: "中国", latitude: 22.5431, longitude: 114.0579),
        CitySearchResult(name: "成都", region: "四川省", country: "中国", latitude: 30.5728, longitude: 104.0668),
        CitySearchResult(name: "哈尔滨", region: "黑龙江省", country: "中国", latitude: 45.8038, longitude: 126.5350),
        CitySearchResult(name: "东京", region: "东京都", country: "日本", latitude: 35.6762, longitude: 139.6503)
    ]
}
