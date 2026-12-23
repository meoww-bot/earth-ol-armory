import SwiftUI
import ArmoryCore

/// 战术天气卡片（显示实时位置温度/降雨/风速/温差预警，支持 GPS 刷新与城市搜索切换）
struct WeatherBannerView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var showCitySheet = false

    var weather: WeatherSnapshot { viewModel.weather }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(RPGTheme.accentGold)
                        Button {
                            showCitySheet = true
                        } label: {
                            HStack(spacing: 4) {
                                Text(weather.cityName)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(RPGTheme.textPrimary)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(RPGTheme.textMuted)
                            }
                        }
                        if weather.isFallback {
                            Text("演示")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(RPGTheme.accentGold.opacity(0.2))
                                .foregroundStyle(RPGTheme.accentGold)
                                .clipShape(Capsule())
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(ArmoryFormat.temp(weather.temperatureC))
                            .font(.system(size: 32, weight: .heavy, design: .rounded).monospacedDigit())
                            .foregroundStyle(RPGTheme.textPrimary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(weather.condition.displayName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(RPGTheme.accentCyan)
                            Text("体感 \(ArmoryFormat.temp(weather.apparentTempC)) · \(ArmoryFormat.temp(weather.tempMinC))~\(ArmoryFormat.temp(weather.tempMaxC))")
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(RPGTheme.textSecondary)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 8) {
                    Image(systemName: weather.condition.sfSymbol)
                        .font(.system(size: 30))
                        .foregroundStyle(weather.isRainy ? RPGTheme.accentCyan : RPGTheme.accentGold)
                    HStack(spacing: 6) {
                        Button {
                            Task { await viewModel.refreshWeatherByGPS() }
                        } label: {
                            Group {
                                if viewModel.isLoadingWeather {
                                    ProgressView().scaleEffect(0.75).tint(RPGTheme.accentGold)
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(RPGTheme.textPrimary)
                                }
                            }
                            .frame(width: 28, height: 28)
                            .background(RPGTheme.bgElevated)
                            .clipShape(Circle())
                        }
                        Button {
                            showCitySheet = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(RPGTheme.textPrimary)
                                .frame(width: 28, height: 28)
                                .background(RPGTheme.bgElevated)
                                .clipShape(Circle())
                        }
                    }
                }
            }

            // 指标小格
            HStack(spacing: 12) {
                weatherMetric(icon: "drop.fill", label: "降水", value: "\(weather.precipitationProbability)%", color: RPGTheme.accentCyan)
                weatherMetric(icon: "wind", label: "风速", value: "\(Int(weather.windSpeedKmh.rounded()))km/h", color: RPGTheme.textPrimary)
                weatherMetric(icon: "humidity.fill", label: "湿度", value: "\(weather.humidityPercent)%", color: RPGTheme.accentEmerald)
                weatherMetric(icon: "sun.max.fill", label: "UV", value: "\(Int(weather.uvIndex.rounded()))", color: RPGTheme.accentGold)
            }

            // RPG 环境词条
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(weather.environmentTags, id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(RPGTheme.accentGold)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(RPGTheme.accentGold.opacity(0.12))
                            .clipShape(Capsule())
                    }
                }
            }

            if let error = viewModel.weatherError {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                    Text(error)
                        .font(.system(size: 11))
                }
                .foregroundStyle(RPGTheme.accentDanger)
            }
        }
        .padding(14)
        .rpgCard(borderColor: weather.isRainy ? RPGTheme.accentCyan.opacity(0.35) : RPGTheme.accentGold.opacity(0.28))
        .sheet(isPresented: $showCitySheet) {
            CityPickerSheet(viewModel: viewModel)
        }
    }

    private func weatherMetric(icon: String, label: String, value: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundStyle(color)
            Text(value)
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(RPGTheme.textPrimary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RPGTheme.bgElevated)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// 城市搜索与切换弹窗
private struct CityPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel
    @State private var query = ""
    @State private var results: [CitySearchResult] = []
    @State private var isSearching = false
    @State private var searchError: String?

    var body: some View {
        NavigationStack {
            ZStack {
                RPGTheme.bgPrimary.ignoresSafeArea()
                List {
                    Section("快捷定位") {
                        Button {
                            dismiss()
                            Task { await viewModel.refreshWeatherByGPS() }
                        } label: {
                            Label("使用当前 GPS 位置", systemImage: "location.fill")
                                .foregroundStyle(RPGTheme.accentGold)
                        }
                        .listRowBackground(RPGTheme.bgCard)
                    }

                    if !results.isEmpty {
                        Section("搜索结果") {
                            ForEach(results) { city in
                                cityRow(city)
                            }
                        }
                    }

                    Section("常用城市") {
                        ForEach(WeatherService.quickCities) { city in
                            cityRow(city)
                        }
                    }

                    if let searchError {
                        Section {
                            Text(searchError)
                                .font(.caption)
                                .foregroundStyle(RPGTheme.accentDanger)
                                .listRowBackground(RPGTheme.bgCard)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("切换天气城市")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "输入城市名（如 杭州 / Tokyo）")
            .onSubmit(of: .search) {
                Task { await performSearch() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("搜索") {
                        Task { await performSearch() }
                    }
                    .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty || isSearching)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func cityRow(_ city: CitySearchResult) -> some View {
        Button {
            dismiss()
            Task { await viewModel.refreshWeather(for: city) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(city.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Text(city.displayName)
                        .font(.caption)
                        .foregroundStyle(RPGTheme.textMuted)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(RPGTheme.textMuted)
            }
        }
        .listRowBackground(RPGTheme.bgCard)
    }

    private func performSearch() async {
        isSearching = true
        searchError = nil
        defer { isSearching = false }
        do {
            results = try await viewModel.weatherService.searchCities(query: query)
            if results.isEmpty {
                searchError = "未找到匹配城市，请尝试更短或英文名称。"
            }
        } catch {
            searchError = "搜索失败：\(error.localizedDescription)"
        }
    }
}
