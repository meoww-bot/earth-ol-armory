import SwiftUI
import ArmoryCore

/// 首页：3D 拟人 RPG 角色装备主界面（方案 B：真实 3D 拟人分层换装 + 纯透明底 3D 装备槽 + 全息六维雷达与 2px 极细数据流 + 超薄幽灵描边操作栏）
struct RPGCharacterLoadoutView: View {
    @ObservedObject var viewModel: AppViewModel
    var onOpenAddGear: () -> Void

    @State private var showBodyCalibration = false
    @State private var showCityPicker = false
    @State private var showAISettings = false
    @State private var activeSlotSheet: GearSlot?
    @State private var detailItemID: UUID?

    private let leftSlots: [GearSlot] = [.head, .shell, .mid, .base]
    private let rightSlots: [GearSlot] = [.bottom, .footwear, .bag, .accessory]

    private var summary: ArmorySummary { viewModel.summary }
    private var weather: WeatherSnapshot { viewModel.weather }
    private var equippedMap: [GearSlot: GearItem] { viewModel.equippedBySlot }
    private var recommendation: OutfitRecommendation? { viewModel.currentRecommendation }

    private var characterLevel: Int {
        max(1, summary.activeItems / 2 + 1)
    }

    private var equippedPowerScore: Int {
        equippedMap.values.reduce(0) { $0 + $1.powerScore }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                topHUDBar
                weatherBuffAndSceneStrip
                rpgPaperDollStage
                if viewModel.items.isEmpty {
                    emptyArmoryCallout
                } else {
                    holoRadarTelemetryPanel
                    ghostCyberActionBar
                    maintenanceAlertPill
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .background(
            ZStack {
                RPGTheme.bgPrimary.ignoresSafeArea()
                RadialGradient(
                    colors: [
                        Color(hex: "#22D3EE").opacity(0.11),
                        Color(hex: "#0F172A").opacity(0.42),
                        RPGTheme.bgPrimary
                    ],
                    center: UnitPoint(x: 0.5, y: 0.32),
                    startRadius: 16,
                    endRadius: 330
                )
                .ignoresSafeArea()
            }
        )
        .navigationTitle("地球OL装备助手")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: onOpenAddGear) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(RPGTheme.accentGold)
                }
            }
        }
        .sheet(isPresented: $showBodyCalibration) {
            BodyCalibrationSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showCityPicker) {
            CityPickerSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showAISettings) {
            AISettingsSheet()
        }
        .sheet(item: $activeSlotSheet) { slot in
            RPGSlotInspectorSheet(
                viewModel: viewModel,
                slot: slot,
                onOpenDetail: { itemID in
                    activeSlotSheet = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        detailItemID = itemID
                    }
                },
                onOpenAddGear: {
                    activeSlotSheet = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        onOpenAddGear()
                    }
                }
            )
        }
        .sheet(isPresented: Binding(
            get: { detailItemID != nil },
            set: { if !$0 { detailItemID = nil } }
        )) {
            if let id = detailItemID {
                GearDetailView(viewModel: viewModel, itemID: id)
            }
        }
    }

    // MARK: - 1. 顶部纤细 HUD 胶囊栏

    private var topHUDBar: some View {
        HStack(spacing: 8) {
            Button {
                showBodyCalibration = true
            } label: {
                HStack(spacing: 8) {
                    Text("LV.\(characterLevel)")
                        .font(.system(size: 10, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(.black)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(RPGTheme.accentGold)
                        .clipShape(Capsule())

                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 4) {
                            Text(viewModel.characterProfile.compactSpecText)
                                .font(.system(size: 11.5, weight: .bold).monospacedDigit())
                                .foregroundStyle(RPGTheme.textPrimary)
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(RPGTheme.accentCyan)
                        }
                        HStack(spacing: 5) {
                            Text("战力 \(equippedPowerScore)")
                                .font(.system(size: 9.5, weight: .semibold).monospacedDigit())
                                .foregroundStyle(RPGTheme.accentGold)
                            if let rec = recommendation {
                                Text("· \(rec.breakdown.comfortRangeText)")
                                    .font(.system(size: 9.5).monospacedDigit())
                                    .foregroundStyle(RPGTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(hex: "#111723").opacity(0.88))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.11), lineWidth: 1))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            Button {
                showCityPicker = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: weather.condition.sfSymbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(weather.isRainy ? RPGTheme.accentCyan : RPGTheme.accentGold)
                    VStack(alignment: .trailing, spacing: 0.5) {
                        Text(ArmoryFormat.temp(weather.temperatureC))
                            .font(.system(size: 12, weight: .heavy, design: .rounded).monospacedDigit())
                            .foregroundStyle(RPGTheme.textPrimary)
                        Text("\(weather.cityName)·\(weather.condition.displayName)")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(RPGTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(hex: "#111723").opacity(0.88))
                .overlay(
                    Capsule().strokeBorder(
                        (weather.isRainy ? RPGTheme.accentCyan : Color.white).opacity(weather.isRainy ? 0.38 : 0.12),
                        lineWidth: 1
                    )
                )
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 2. 场景与环境 Buff 轻量条

    private var weatherBuffAndSceneStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Menu {
                    ForEach(OutfitScene.allCases) { scene in
                        Button {
                            viewModel.selectedScene = scene
                            viewModel.recomputeRecommendations()
                        } label: {
                            HStack {
                                Text(scene.displayName)
                                if viewModel.selectedScene == scene {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(viewModel.selectedScene.displayName)
                            .font(.system(size: 10, weight: .bold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .foregroundStyle(RPGTheme.accentCyan)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RPGTheme.accentCyan.opacity(0.12))
                    .overlay(Capsule().strokeBorder(RPGTheme.accentCyan.opacity(0.45), lineWidth: 0.8))
                    .clipShape(Capsule())
                }

                ForEach(weather.environmentTags, id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(RPGTheme.accentGold.opacity(0.92))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RPGTheme.accentGold.opacity(0.08))
                        .overlay(Capsule().strokeBorder(RPGTheme.accentGold.opacity(0.24), lineWidth: 0.8))
                        .clipShape(Capsule())
                }
            }
        }
    }

    // MARK: - 3. 核心 3D 拟人角色 + 左右 8 纯透明装备槽舞台

    private var rpgPaperDollStage: some View {
        HStack(alignment: .center, spacing: 4) {
            VStack(spacing: 8) {
                ForEach(leftSlots) { slot in
                    slotCard(for: slot)
                }
            }
            .frame(width: 72)

            centerCharacterStage
                .frame(maxWidth: .infinity)

            VStack(spacing: 8) {
                ForEach(rightSlots) { slot in
                    slotCard(for: slot)
                }
            }
            .frame(width: 72)
        }
    }

    private var centerCharacterStage: some View {
        VStack(spacing: 4) {
            // 极简风格配色胶囊
            HStack(spacing: 5) {
                if let rec = recommendation, !equippedMap.isEmpty {
                    Text(rec.harmony.paletteLabel)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(RPGTheme.accentGold)
                        .lineLimit(1)
                    Text("·")
                        .font(.system(size: 10))
                        .foregroundStyle(RPGTheme.textMuted)
                    Text("\(Int(rec.breakdown.totalScore.rounded()))分")
                        .font(.system(size: 10.5, weight: .heavy).monospacedDigit())
                        .foregroundStyle(RPGTheme.accentEmerald)
                } else {
                    Text("等待装配")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(RPGTheme.textSecondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 3.5)
            .background(Color(hex: "#0E1420").opacity(0.86))
            .overlay(Capsule().strokeBorder(RPGTheme.accentGold.opacity(0.38), lineWidth: 0.8))
            .clipShape(Capsule())

            // 中央主舞台：高清 3D 拟人分层换装 或 AI 定妆照
            ZStack {
                if viewModel.useAITryOnDisplay, let aiImg = viewModel.aiTryOnImage {
                    Image(uiImage: aiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 308)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(RPGTheme.accentCyan.opacity(0.45), lineWidth: 1)
                        )
                        .transition(.opacity)
                } else {
                    RealisticAvatarStageView(
                        profile: viewModel.characterProfile,
                        equippedBySlot: equippedMap,
                        stageHeight: 308,
                        allowsDragTilt: true
                    )
                }

                if viewModel.isGeneratingTryOn {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.black.opacity(0.68))
                        VStack(spacing: 8) {
                            ProgressView()
                                .scaleEffect(1.05)
                                .tint(RPGTheme.accentCyan)
                            Text("AI 正在生成定妆照…")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(RPGTheme.textPrimary)
                        }
                    }
                    .frame(height: 308)
                }
            }

            // 舞台底部极细双模切换 + 负重/保暖值
            HStack(spacing: 6) {
                Button {
                    if viewModel.useAITryOnDisplay {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.useAITryOnDisplay = false
                        }
                    } else if viewModel.aiTryOnImage != nil {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.useAITryOnDisplay = true
                        }
                    } else {
                        Task { await viewModel.generateAITryOn() }
                    }
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: viewModel.useAITryOnDisplay ? "person.fill" : "sparkles")
                            .font(.system(size: 9.5, weight: .bold))
                        Text(viewModel.useAITryOnDisplay ? "实时 3D" : (viewModel.aiTryOnImage != nil ? "AI 定妆" : "AI 试穿"))
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundStyle(viewModel.useAITryOnDisplay ? RPGTheme.accentCyan : RPGTheme.accentGold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Color(hex: "#101725").opacity(0.90))
                    .overlay(
                        Capsule().strokeBorder(
                            (viewModel.useAITryOnDisplay ? RPGTheme.accentCyan : RPGTheme.accentGold).opacity(0.42),
                            lineWidth: 0.8
                        )
                    )
                    .clipShape(Capsule())
                }
                .disabled(viewModel.isGeneratingTryOn || equippedMap.isEmpty)

                if let rec = recommendation, !equippedMap.isEmpty {
                    HStack(spacing: 4) {
                        Text(ArmoryFormat.weight(rec.breakdown.totalWeightGrams))
                            .foregroundStyle(RPGTheme.textSecondary)
                        Text("·")
                            .foregroundStyle(RPGTheme.textMuted)
                        Text(String(format: "%.1f CLO", rec.breakdown.totalCLO))
                            .foregroundStyle(RPGTheme.accentCyan)
                    }
                    .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Color(hex: "#0E1420").opacity(0.84))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8))
                    .clipShape(Capsule())
                }
            }

            if let err = viewModel.tryOnError {
                HStack(spacing: 6) {
                    Text(err)
                        .font(.system(size: 10))
                        .foregroundStyle(RPGTheme.accentDanger)
                        .lineLimit(2)
                    Button("配置") {
                        showAISettings = true
                    }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(RPGTheme.accentCyan)
                }
                .padding(.horizontal, 6)
            }
        }
    }

    // MARK: - 纯透明底 3D 单品装备槽卡片（无人物、无底图方块）

    private func slotCard(for slot: GearSlot) -> some View {
        let equipped = equippedMap[slot]
        let isLocked = viewModel.lockedSlots[slot] != nil

        return Button {
            activeSlotSheet = slot
        } label: {
            if let item = equipped {
                ZStack {
                    // 浮空透明 3D 单品图标
                    TransparentSlotIconView(item: item, size: 54)
                        .offset(y: -3)

                    // 右上角稀有度光点
                    VStack {
                        HStack {
                            if isLocked {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 7.5, weight: .bold))
                                    .foregroundStyle(.black)
                                    .padding(2.5)
                                    .background(RPGTheme.accentGold)
                                    .clipShape(Circle())
                            }
                            Spacer()
                            Circle()
                                .fill(item.rarity.color)
                                .frame(width: 5.5, height: 5.5)
                                .shadow(color: item.rarity.color.opacity(0.95), radius: 3)
                        }
                        Spacer()
                        // 底部超细 2px 耐久发光线
                        GeometryReader { geo in
                            let ratio = CGFloat(max(0, min(1, item.durabilityPercentage / 100.0)))
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.11))
                                Capsule()
                                    .fill(durabilityColor(for: item.durabilityPercentage))
                                    .frame(width: max(3, geo.size.width * ratio))
                            }
                        }
                        .frame(height: 2.2)
                        .padding(.horizontal, 4)
                    }
                    .padding(6)
                }
                .frame(width: 72, height: 78)
                .background(Color(hex: "#111724").opacity(0.88))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(item.rarity.color.opacity(0.68), lineWidth: 1.1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .shadow(color: item.rarity.color.opacity(0.22), radius: 6, y: 2)
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .light))
                        .foregroundStyle(RPGTheme.textMuted.opacity(0.65))
                    Text(slot.shortName)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(RPGTheme.textMuted.opacity(0.75))
                }
                .frame(width: 72, height: 78)
                .background(Color(hex: "#101622").opacity(0.55))
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.11), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
        }
        .buttonStyle(.plain)
    }

    private func durabilityColor(for percent: Double) -> Color {
        if percent >= 60 { return RPGTheme.accentEmerald }
        if percent >= 30 { return RPGTheme.accentGold }
        return RPGTheme.accentDanger
    }

    // MARK: - 4. 方案 B 底部：全息六维雷达 + 2px 极细数据流遥测面板

    private struct TelemetryMetric: Identifiable {
        let id: String
        let label: String
        let shortLabel: String
        let value: Int
        let weatherTarget: Int?
        let hexColor: String
    }

    private func weatherTargets() -> (warmth: Int?, waterproof: Int?, windproof: Int?, breathability: Int?) {
        let t = weather.apparentTempC
        let warmthReq: Int? = t <= 0 ? 85 : (t <= 8 ? 72 : (t <= 15 ? 60 : nil))
        let wpReq: Int? = weather.isRainy ? (weather.precipitationProbability >= 70 ? 80 : 70) : nil
        let windReq: Int? = weather.isWindy ? 70 : (weather.windSpeedKmh >= 15 ? 58 : nil)
        let breathReq: Int? = t >= 24 ? 72 : nil
        return (warmthReq, wpReq, windReq, breathReq)
    }

    private func telemetryMetrics(from stats: GearStats) -> [TelemetryMetric] {
        let req = weatherTargets()
        return [
            TelemetryMetric(id: "warmth", label: "保暖", shortLabel: "暖", value: stats.warmth, weatherTarget: req.warmth, hexColor: "#F97316"),
            TelemetryMetric(id: "waterproof", label: "防水", shortLabel: "水", value: stats.waterproof, weatherTarget: req.waterproof, hexColor: "#38BDF8"),
            TelemetryMetric(id: "windproof", label: "防风", shortLabel: "风", value: stats.windproof, weatherTarget: req.windproof, hexColor: "#22D3EE"),
            TelemetryMetric(id: "breathability", label: "透气", shortLabel: "透", value: stats.breathability, weatherTarget: req.breathability, hexColor: "#34D399"),
            TelemetryMetric(id: "mobility", label: "机动", shortLabel: "动", value: stats.mobility, weatherTarget: nil, hexColor: "#A78BFA"),
            TelemetryMetric(id: "versatility", label: "百搭", shortLabel: "搭", value: stats.versatility, weatherTarget: nil, hexColor: "#FBBF24")
        ]
    }

    private var holoRadarTelemetryPanel: some View {
        let stats = viewModel.outfitAggregateStats
        let metrics = telemetryMetrics(from: stats)
        let matchScore = Int((recommendation?.breakdown.totalScore ?? stats.compositeScore).rounded())
        let verdict = weatherVerdict(metrics: metrics)

        return HStack(spacing: 12) {
            // 左半区：青金全息六维雷达（叠实时天气需求多边形）
            HoloHexRadarView(
                values: metrics.map { Double($0.value) / 100.0 },
                targets: metrics.map { Double($0.weatherTarget ?? 55) / 100.0 },
                shortLabels: metrics.map(\.shortLabel),
                matchScore: matchScore,
                isAlert: !verdict.ok
            )
            .frame(width: 132, height: 132)

            // 极细垂直分割线
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 0.8, height: 112)

            // 右半区：智能评估状态 + 6 行 2px 极细激光数据流
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(verdict.color)
                        .frame(width: 5.5, height: 5.5)
                        .shadow(color: verdict.color.opacity(0.9), radius: 3)
                    Text(verdict.text)
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(verdict.color)
                        .lineLimit(1)
                }

                VStack(spacing: 6.5) {
                    ForEach(metrics) { m in
                        let shortfall = m.weatherTarget.map { m.value < $0 } ?? false
                        let lineColor = shortfall ? RPGTheme.accentDanger : Color(hex: m.hexColor)

                        HStack(spacing: 6) {
                            Text(m.label)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(shortfall ? Color(hex: "#FCA5A5") : RPGTheme.textSecondary)
                                .frame(width: 24, alignment: .leading)

                            GeometryReader { geo in
                                let w = geo.size.width
                                let valRatio = CGFloat(max(0, min(100, m.value))) / 100.0
                                ZStack(alignment: .leading) {
                                    // 极细 2px 底轨
                                    Capsule()
                                        .fill(Color.white.opacity(0.09))
                                        .frame(height: 2.2)

                                    // 极细 2px 渐变光束
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [lineColor.opacity(0.42), lineColor],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(3, w * valRatio), height: 2.2)
                                        .shadow(color: lineColor.opacity(0.65), radius: 3)

                                    // 动态天气及格线极细竖针
                                    if let req = m.weatherTarget {
                                        let reqX = w * CGFloat(max(0, min(100, req))) / 100.0
                                        Rectangle()
                                            .fill(shortfall ? RPGTheme.accentGold : Color.white.opacity(0.85))
                                            .frame(width: 1.2, height: 7)
                                            .offset(x: max(0, min(w - 1.2, reqX)))
                                    }
                                }
                                .frame(maxHeight: .infinity)
                            }
                            .frame(height: 10)

                            Text("\(m.value)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(shortfall ? Color(hex: "#FCA5A5") : RPGTheme.textPrimary)
                                .frame(width: 22, alignment: .trailing)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(Color(hex: "#0A0F18").opacity(0.92))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(
                    (verdict.ok ? Color(hex: "#22D3EE") : RPGTheme.accentGold).opacity(0.28),
                    lineWidth: 1
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private func weatherVerdict(metrics: [TelemetryMetric]) -> (text: String, color: Color, ok: Bool) {
        let missing = metrics.filter { m in
            guard let req = m.weatherTarget else { return false }
            return m.value < req
        }
        if let first = missing.first {
            let names = missing.prefix(2).map(\.label).joined(separator: "/")
            return ("\(names)偏低 · 建议微调", first.id == "waterproof" ? RPGTheme.accentDanger : RPGTheme.accentGold, false)
        }
        return ("\(weather.condition.displayName)适配 · 全项达标", RPGTheme.accentEmerald, true)
    }

    // MARK: - 5. 方案 B 超薄 34pt 幽灵细描边操作栏

    private var ghostCyberActionBar: some View {
        HStack(spacing: 8) {
            Button {
                viewModel.rerollLoadout()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("重抽搭配")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundStyle(RPGTheme.textPrimary.opacity(0.9))
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(Color(hex: "#0E141F").opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color(hex: "#94A3B8").opacity(0.32), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            Button {
                viewModel.smartMatchLoadout()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10.5, weight: .bold))
                    Text("AI 智能出装")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundStyle(Color(hex: "#67E8F9"))
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(Color(hex: "#0A2230").opacity(0.88))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color(hex: "#22D3EE").opacity(0.75), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .shadow(color: Color(hex: "#22D3EE").opacity(0.18), radius: 5, y: 1)
            }

            Button {
                viewModel.equipCurrentLoadout()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 10.5, weight: .bold))
                    Text("穿戴出战")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundStyle(Color(hex: "#FBBF24"))
                .frame(maxWidth: .infinity)
                .frame(height: 34)
                .background(Color(hex: "#2E200A").opacity(0.90))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(RPGTheme.accentGold.opacity(0.86), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .shadow(color: RPGTheme.accentGold.opacity(0.22), radius: 5, y: 1)
            }
        }
    }

    // MARK: - 6. 养护告警 & 空库提示

    @ViewBuilder
    private var maintenanceAlertPill: some View {
        if summary.needsWashCount > 0 || summary.lowDurabilityCount > 0 {
            HStack(spacing: 7) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(RPGTheme.accentGold)
                Text("养护提醒：\(summary.needsWashCount) 件待清洗 · \(summary.lowDurabilityCount) 件耐久低于 40%")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(RPGTheme.textSecondary)
                Spacer()
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(RPGTheme.accentGold.opacity(0.08))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(RPGTheme.accentGold.opacity(0.24), lineWidth: 0.8)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private var emptyArmoryCallout: some View {
        VStack(spacing: 10) {
            Text("角色装备槽空着呢")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            Text("点击右上角「+」录入你的外套、裤子或鞋履，\n它们会直接穿到 3D 拟人角色身上，并按实时天气智能配装。")
                .font(.system(size: 11.5))
                .foregroundStyle(RPGTheme.textSecondary)
                .multilineTextAlignment(.center)
            Button(action: onOpenAddGear) {
                Label("录入第一件装备", systemImage: "plus.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RPGTheme.accentGold)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 9)
                    .background(RPGTheme.accentGold.opacity(0.15))
                    .overlay(Capsule().strokeBorder(RPGTheme.accentGold.opacity(0.85), lineWidth: 1))
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .rpgCard(borderColor: RPGTheme.accentCyan.opacity(0.25))
    }
}

/// 方案 B 专属：全息六维战术雷达图（支持实时天气需求边界与当前套装覆盖面双层叠加）
private struct HoloHexRadarView: View {
    let values: [Double]
    let targets: [Double]
    let shortLabels: [String]
    let matchScore: Int
    let isAlert: Bool

    var body: some View {
        ZStack {
            Canvas { ctx, size in
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                let radius = min(size.width, size.height) * 0.36
                let count = max(3, values.count)

                func vertex(index: Int, scale: Double) -> CGPoint {
                    let angle = (-90.0 + Double(index) * (360.0 / Double(count))) * .pi / 180.0
                    let r = radius * CGFloat(max(0.08, min(1.0, scale)))
                    return CGPoint(
                        x: center.x + CGFloat(cos(angle)) * r,
                        y: center.y + CGFloat(sin(angle)) * r
                    )
                }

                // 3 层同心六边形细网格
                for ring in [0.35, 0.68, 1.0] {
                    var hex = Path()
                    for i in 0..<count {
                        let pt = vertex(index: i, scale: ring)
                        if i == 0 { hex.move(to: pt) } else { hex.addLine(to: pt) }
                    }
                    hex.closeSubpath()
                    ctx.stroke(
                        hex,
                        with: .color(Color(hex: "#38BDF8").opacity(ring == 1.0 ? 0.28 : 0.14)),
                        lineWidth: 0.8
                    )
                }

                // 6 条轴线
                for i in 0..<count {
                    var spoke = Path()
                    spoke.move(to: center)
                    spoke.addLine(to: vertex(index: i, scale: 1.0))
                    ctx.stroke(spoke, with: .color(Color(hex: "#38BDF8").opacity(0.14)), lineWidth: 0.7)
                }

                // 实时天气需求多边形（琥珀金细虚线）
                if targets.count == count {
                    var reqPath = Path()
                    for i in 0..<count {
                        let pt = vertex(index: i, scale: targets[i])
                        if i == 0 { reqPath.move(to: pt) } else { reqPath.addLine(to: pt) }
                    }
                    reqPath.closeSubpath()
                    ctx.stroke(
                        reqPath,
                        with: .color(RPGTheme.accentGold.opacity(0.60)),
                        style: StrokeStyle(lineWidth: 0.9, dash: [3, 2])
                    )
                }

                // 当前套装六维能量覆盖面
                let mainColor = isAlert ? RPGTheme.accentGold : Color(hex: "#22D3EE")
                var valPath = Path()
                for i in 0..<count {
                    let pt = vertex(index: i, scale: values[i])
                    if i == 0 { valPath.move(to: pt) } else { valPath.addLine(to: pt) }
                }
                valPath.closeSubpath()
                ctx.fill(valPath, with: .color(mainColor.opacity(0.18)))
                ctx.stroke(valPath, with: .color(mainColor.opacity(0.92)), lineWidth: 1.4)

                // 顶点发光光点
                for i in 0..<count {
                    let pt = vertex(index: i, scale: values[i])
                    let dot = CGRect(x: pt.x - 2.2, y: pt.y - 2.2, width: 4.4, height: 4.4)
                    ctx.fill(Path(ellipseIn: dot), with: .color(Color(hex: "#E0F2FE")))
                }
            }

            // 外围 6 个维度简字标签
            GeometryReader { geo in
                let center = CGPoint(x: geo.size.width * 0.5, y: geo.size.height * 0.5)
                let labelR = min(geo.size.width, geo.size.height) * 0.46
                ForEach(0..<shortLabels.count, id: \.self) { idx in
                    let angle = (-90.0 + Double(idx) * 60.0) * .pi / 180.0
                    let x = center.x + CGFloat(cos(angle)) * labelR
                    let y = center.y + CGFloat(sin(angle)) * labelR
                    Text(shortLabels[idx])
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(RPGTheme.textSecondary)
                        .position(x: x, y: y)
                }
            }

            // 中央综合匹配分
            VStack(spacing: -1) {
                Text("\(matchScore)")
                    .font(.system(size: 18, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.white)
                Text("MATCH")
                    .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(isAlert ? RPGTheme.accentGold : Color(hex: "#22D3EE"))
            }
        }
    }
}

/// 单个装备槽位换装/详情/锁定/脱下抽屉
private struct RPGSlotInspectorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel
    let slot: GearSlot
    var onOpenDetail: (UUID) -> Void
    var onOpenAddGear: () -> Void

    private var equipped: GearItem? { viewModel.equippedBySlot[slot] }

    private var candidates: [GearItem] {
        viewModel.items.filter { $0.slot == slot && $0.status.canEquip }
    }

    private var otherEquipped: [GearItem] {
        viewModel.equippedBySlot
            .filter { $0.key != slot }
            .map(\.value)
    }

    var body: some View {
        NavigationStack {
            List {
                if let current = equipped {
                    let isLocked = viewModel.lockedSlots[slot] == current.id
                    Section("当前已穿戴") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 12) {
                                TransparentSlotIconView(item: current, size: 52)
                                    .frame(width: 58, height: 58)
                                    .background(RPGTheme.bgElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(current.displayTitle)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(RPGTheme.textPrimary)
                                    HStack(spacing: 8) {
                                        RarityBadge(rarity: current.rarity)
                                        ColorSwatchBadge(color: current.primaryColor)
                                    }
                                    Text("战力 \(current.powerScore) · 耐久 \(Int(current.durabilityPercentage.rounded()))% · \(current.tempRange.displayText)")
                                        .font(.system(size: 11).monospacedDigit())
                                        .foregroundStyle(RPGTheme.textSecondary)
                                }
                            }

                            HStack(spacing: 8) {
                                Button {
                                    onOpenDetail(current.id)
                                } label: {
                                    Label("详情", systemImage: "info.circle")
                                        .font(.system(size: 12, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(RPGTheme.bgElevated)
                                        .foregroundStyle(RPGTheme.textPrimary)
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    viewModel.toggleLock(slot: slot, itemID: current.id)
                                } label: {
                                    Label(isLocked ? "已锁定" : "锁定", systemImage: isLocked ? "lock.fill" : "lock.open")
                                        .font(.system(size: 12, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(isLocked ? RPGTheme.accentGold.opacity(0.18) : RPGTheme.bgElevated)
                                        .foregroundStyle(isLocked ? RPGTheme.accentGold : RPGTheme.textPrimary)
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    viewModel.unequipSlot(slot)
                                    dismiss()
                                } label: {
                                    Label("脱下", systemImage: "minus.circle")
                                        .font(.system(size: 12, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(RPGTheme.accentDanger.opacity(0.16))
                                        .foregroundStyle(RPGTheme.accentDanger)
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(RPGTheme.bgCard)
                    }
                }

                Section(candidates.isEmpty ? "该槽位暂无装备" : "点击试穿替换 (\(candidates.count)件)") {
                    if candidates.isEmpty {
                        Button {
                            onOpenAddGear()
                        } label: {
                            Label("录入新的「\(slot.displayName)」装备", systemImage: "plus.circle.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(RPGTheme.accentGold)
                        }
                        .listRowBackground(RPGTheme.bgCard)
                    } else {
                        ForEach(candidates) { item in
                            let isCurrent = item.id == equipped?.id
                            let harmonyScore = ColorHarmonyEngine.candidateColorScore(candidate: item, existing: otherEquipped)
                            Button {
                                viewModel.overrideSlot(slot, with: item.id)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    TransparentSlotIconView(item: item, size: 44)
                                        .frame(width: 48, height: 48)
                                        .background(RPGTheme.bgElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(item.displayTitle)
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(RPGTheme.textPrimary)
                                                .lineLimit(1)
                                            if isCurrent {
                                                Text("已装备")
                                                    .font(.system(size: 9, weight: .black))
                                                    .foregroundStyle(.black)
                                                    .padding(.horizontal, 5)
                                                    .padding(.vertical, 2)
                                                    .background(RPGTheme.accentGold)
                                                    .clipShape(Capsule())
                                            }
                                        }
                                        HStack(spacing: 8) {
                                            ColorSwatchBadge(color: item.primaryColor)
                                            Text(item.tempRange.displayText)
                                                .font(.system(size: 10).monospacedDigit())
                                                .foregroundStyle(RPGTheme.accentCyan)
                                        }
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("配色 \(Int(harmonyScore.rounded()))")
                                            .font(.system(size: 11, weight: .bold).monospacedDigit())
                                            .foregroundStyle(harmonyScore >= 85 ? RPGTheme.accentEmerald : RPGTheme.accentGold)
                                        Text("耐久 \(Int(item.durabilityPercentage.rounded()))%")
                                            .font(.system(size: 10).monospacedDigit())
                                            .foregroundStyle(RPGTheme.textMuted)
                                    }
                                }
                            }
                            .listRowBackground(RPGTheme.bgCard)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(RPGTheme.bgPrimary.ignoresSafeArea())
            .navigationTitle("装备槽 · \(slot.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onOpenAddGear()
                    } label: {
                        Image(systemName: "plus")
                            .foregroundStyle(RPGTheme.accentGold)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.medium, .large])
    }
}
