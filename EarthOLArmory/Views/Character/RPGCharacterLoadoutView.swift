import SwiftUI
import ArmoryCore

/// 首页：3D RPG 角色装备主界面（左右 8 槽纸娃娃 + 中央 3D 实时/AI 试穿舞台 + 底部六维属性条面板）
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
            VStack(spacing: 12) {
                topHUDBar
                weatherBuffAndSceneStrip
                rpgPaperDollStage
                if viewModel.items.isEmpty {
                    emptyArmoryCallout
                } else {
                    attributePanelCard
                    rpgActionBar
                    maintenanceAlertPill
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 18)
        }
        .background(
            ZStack {
                RPGTheme.bgPrimary.ignoresSafeArea()
                RadialGradient(
                    colors: [
                        RPGTheme.accentCyan.opacity(0.11),
                        Color(hex: "#0F172A").opacity(0.45),
                        RPGTheme.bgPrimary
                    ],
                    center: UnitPoint(x: 0.5, y: 0.30),
                    startRadius: 20,
                    endRadius: 340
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
                        .font(.system(size: 20))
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

    // MARK: - 1. 顶部 RPG 角色与天气 HUD

    private var topHUDBar: some View {
        HStack(spacing: 8) {
            // 左侧：等级 + 身高体重校准入口 + 战力
            Button {
                showBodyCalibration = true
            } label: {
                HStack(spacing: 8) {
                    Text("LV.\(characterLevel)")
                        .font(.system(size: 11, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(.black)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(RPGTheme.accentGold)
                        .clipShape(Capsule())

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(viewModel.characterProfile.compactSpecText)
                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                .foregroundStyle(RPGTheme.textPrimary)
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(RPGTheme.accentCyan)
                        }
                        HStack(spacing: 6) {
                            Text("⚡ 战力 \(equippedPowerScore)")
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .foregroundStyle(RPGTheme.accentGold)
                            if let rec = recommendation {
                                Text("· 舒适 \(rec.breakdown.comfortRangeText)")
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(RPGTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(RPGTheme.bgCard.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(RPGTheme.accentGold.opacity(0.32), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            // 右侧：实时天气紧凑胶囊（点击切换城市/GPS）
            Button {
                showCityPicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: weather.condition.sfSymbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(weather.isRainy ? RPGTheme.accentCyan : RPGTheme.accentGold)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(ArmoryFormat.temp(weather.temperatureC))
                            .font(.system(size: 13, weight: .heavy, design: .rounded).monospacedDigit())
                            .foregroundStyle(RPGTheme.textPrimary)
                        Text("\(weather.cityName)·\(weather.condition.displayName)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(RPGTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(RPGTheme.bgCard.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            (weather.isRainy ? RPGTheme.accentCyan : RPGTheme.borderSubtle).opacity(0.55),
                            lineWidth: 1
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 2. 天气 Buff / Debuff 与场景快捷切换栏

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
                    HStack(spacing: 4) {
                        Image(systemName: "flag.fill")
                            .font(.system(size: 9))
                        Text(viewModel.selectedScene.displayName)
                            .font(.system(size: 10, weight: .bold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(RPGTheme.accentCyan)
                    .clipShape(Capsule())
                }

                ForEach(weather.environmentTags, id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(RPGTheme.accentGold)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(RPGTheme.accentGold.opacity(0.12))
                        .overlay(Capsule().strokeBorder(RPGTheme.accentGold.opacity(0.30), lineWidth: 1))
                        .clipShape(Capsule())
                }
            }
        }
    }

    // MARK: - 3. 核心 3D 纸娃娃 + 左右 8 装备槽舞台

    private var rpgPaperDollStage: some View {
        HStack(alignment: .center, spacing: 6) {
            // 左侧 4 槽：头部 / 外壳 / 中层 / 贴身
            VStack(spacing: 8) {
                ForEach(leftSlots) { slot in
                    slotCard(for: slot)
                }
            }
            .frame(width: 74)

            // 中央 3D 角色 / AI 试穿立绘舞台
            centerCharacterStage
                .frame(maxWidth: .infinity)

            // 右侧 4 槽：下装 / 鞋履 / 包袋 / 配件
            VStack(spacing: 8) {
                ForEach(rightSlots) { slot in
                    slotCard(for: slot)
                }
            }
            .frame(width: 74)
        }
    }

    private var centerCharacterStage: some View {
        VStack(spacing: 6) {
            // 配色风格与评分顶标
            HStack(spacing: 6) {
                if let rec = recommendation, !equippedMap.isEmpty {
                    Text(rec.harmony.paletteLabel)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(RPGTheme.accentGold)
                        .lineLimit(1)
                    Text("|")
                        .font(.system(size: 10))
                        .foregroundStyle(RPGTheme.textMuted)
                    Text("\(Int(rec.breakdown.totalScore.rounded()))分")
                        .font(.system(size: 11, weight: .black).monospacedDigit())
                        .foregroundStyle(RPGTheme.accentEmerald)
                } else {
                    Text("等待装配")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(RPGTheme.textSecondary)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(Color(hex: "#0F1522").opacity(0.88))
            .overlay(Capsule().strokeBorder(RPGTheme.accentGold.opacity(0.45), lineWidth: 1))
            .clipShape(Capsule())

            // 主舞台（3D SceneKit 或 AI 定妆照）
            ZStack {
                if viewModel.useAITryOnDisplay, let aiImg = viewModel.aiTryOnImage {
                    Image(uiImage: aiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 288)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(RPGTheme.accentGold.opacity(0.42), lineWidth: 1.2)
                        )
                        .transition(.opacity)
                } else {
                    SceneKitCharacterView(
                        profile: viewModel.characterProfile,
                        equippedBySlot: equippedMap,
                        initialYawDegrees: 14,
                        allowsHorizontalRotation: true
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 288)
                }

                if viewModel.isGeneratingTryOn {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color.black.opacity(0.68))
                        VStack(spacing: 8) {
                            ProgressView()
                                .scaleEffect(1.1)
                                .tint(RPGTheme.accentGold)
                            Text("AI 正在试穿当前装备…")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(RPGTheme.textPrimary)
                        }
                    }
                    .frame(height: 288)
                }
            }

            // 舞台底部双模切换 + 总重/CLO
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
                    HStack(spacing: 4) {
                        Image(systemName: viewModel.useAITryOnDisplay ? "cube.transparent" : "sparkles")
                            .font(.system(size: 10, weight: .bold))
                        Text(viewModel.useAITryOnDisplay ? "切回 3D" : (viewModel.aiTryOnImage != nil ? "AI 定妆" : "AI 试穿"))
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(viewModel.useAITryOnDisplay ? RPGTheme.accentCyan : RPGTheme.accentGold)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color(hex: "#121A2B").opacity(0.92))
                    .overlay(
                        Capsule().strokeBorder(
                            (viewModel.useAITryOnDisplay ? RPGTheme.accentCyan : RPGTheme.accentGold).opacity(0.45),
                            lineWidth: 1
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
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color(hex: "#0F1522").opacity(0.85))
                    .overlay(Capsule().strokeBorder(RPGTheme.borderSubtle, lineWidth: 1))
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
                    .foregroundStyle(RPGTheme.accentGold)
                }
                .padding(.horizontal, 8)
            }
        }
    }

    // MARK: - 单个装备槽位卡片

    private func slotCard(for slot: GearSlot) -> some View {
        let equipped = equippedMap[slot]
        let isLocked = viewModel.lockedSlots[slot] != nil

        return Button {
            activeSlotSheet = slot
        } label: {
            if let item = equipped {
                VStack(spacing: 4) {
                    ZStack(alignment: .topTrailing) {
                        GearThumbnailView(item: item, size: 46, cornerRadius: 10)

                        // 稀有度角标圆点
                        Circle()
                            .fill(item.rarity.color)
                            .frame(width: 7, height: 7)
                            .shadow(color: item.rarity.color.opacity(0.9), radius: 3)
                            .padding(3)

                        if isLocked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(3)
                                .background(RPGTheme.accentGold)
                                .clipShape(Circle())
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                .offset(x: -2, y: -2)
                        }
                    }

                    Text(slot.shortName)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(RPGTheme.textSecondary)
                        .lineLimit(1)

                    // 迷你耐久血条
                    GeometryReader { geo in
                        let ratio = max(0, min(1, item.durabilityPercentage / 100.0))
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.10))
                            Capsule()
                                .fill(durabilityColor(for: item.durabilityPercentage))
                                .frame(width: geo.size.width * CGFloat(ratio))
                        }
                    }
                    .frame(height: 3.5)
                    .padding(.horizontal, 4)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 4)
                .frame(width: 74, height: 82)
                .background(RPGTheme.bgCard.opacity(0.94))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(item.rarity.color.opacity(0.62), lineWidth: 1.3)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: item.rarity.color.opacity(0.22), radius: 6, y: 2)
            } else {
                VStack(spacing: 5) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.03))
                            .frame(width: 40, height: 40)
                        Image(systemName: slot.sfSymbol)
                            .font(.system(size: 16))
                            .foregroundStyle(RPGTheme.textMuted.opacity(0.75))
                    }
                    Text(slot.shortName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(RPGTheme.textMuted)
                }
                .frame(width: 74, height: 82)
                .background(RPGTheme.bgCard.opacity(0.50))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            Color.white.opacity(0.16),
                            style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                        )
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .buttonStyle(.plain)
    }

    private func durabilityColor(for percent: Double) -> Color {
        if percent >= 60 { return RPGTheme.accentEmerald }
        if percent >= 30 { return RPGTheme.accentGold }
        return RPGTheme.accentDanger
    }

    // MARK: - 4. 底部六维属性条总览卡片（与 v1 预览版结合）

    private var attributePanelCard: some View {
        let stats = viewModel.outfitAggregateStats
        let verdict = weatherVerdict(for: stats)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text("当前套装属性面板")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Spacer()
                Text(verdict.text)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(verdict.color)
                    .lineLimit(1)
            }

            // 3x2 六维彩色进度条
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ],
                spacing: 10
            ) {
                ForEach(statBarEntries(from: stats)) { dim in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(dim.label)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(RPGTheme.textSecondary)
                            Spacer()
                            Text("\(dim.value)")
                                .font(.system(size: 11, weight: .heavy).monospacedDigit())
                                .foregroundStyle(RPGTheme.textPrimary)
                        }
                        GeometryReader { geo in
                            let ratio = CGFloat(max(0, min(100, dim.value))) / 100.0
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.08))
                                Capsule()
                                    .fill(Color(hex: dim.hexColor))
                                    .frame(width: geo.size.width * ratio)
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
        }
        .padding(14)
        .rpgCard(borderColor: RPGTheme.borderSubtle)
    }

    private struct StatBarEntry: Identifiable {
        let id: String
        let label: String
        let value: Int
        let hexColor: String
    }

    private func statBarEntries(from stats: GearStats) -> [StatBarEntry] {
        [
            StatBarEntry(id: "warmth", label: "保暖", value: stats.warmth, hexColor: "#F97316"),
            StatBarEntry(id: "waterproof", label: "防水", value: stats.waterproof, hexColor: "#38BDF8"),
            StatBarEntry(id: "windproof", label: "防风", value: stats.windproof, hexColor: "#22D3EE"),
            StatBarEntry(id: "breathability", label: "透气", value: stats.breathability, hexColor: "#34D399"),
            StatBarEntry(id: "mobility", label: "机动", value: stats.mobility, hexColor: "#A78BFA"),
            StatBarEntry(id: "versatility", label: "百搭", value: stats.versatility, hexColor: "#FBBF24")
        ]
    }

    private func weatherVerdict(for stats: GearStats) -> (text: String, color: Color) {
        if weather.isRainy && stats.waterproof < 65 {
            return ("⚠️ 降雨风险高，建议换防水外壳", RPGTheme.accentDanger)
        }
        if weather.apparentTempC <= 5 && stats.warmth < 72 {
            return ("❄️ 偏冷，建议叠加保暖中层或羽绒", RPGTheme.accentCyan)
        }
        if weather.apparentTempC >= 24 && stats.breathability < 65 {
            return ("🔥 偏热，建议换高透气单品", RPGTheme.accentGold)
        }
        if weather.isWindy && stats.windproof < 65 {
            return ("💨 风力较强，建议加强防风层", RPGTheme.accentCyan)
        }
        return ("✓ 完美匹配当前气候", RPGTheme.accentEmerald)
    }

    // MARK: - 5. 底部 3 颗 RPG 快捷动作按钮

    private var rpgActionBar: some View {
        HStack(spacing: 8) {
            Button {
                viewModel.rerollLoadout()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "dice.fill")
                        .font(.system(size: 12))
                    Text("重抽搭配")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(RPGTheme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(RPGTheme.bgElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Button {
                viewModel.smartMatchLoadout()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12))
                    Text("智能出装")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(RPGTheme.accentCyan)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(RPGTheme.accentCyan.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(RPGTheme.accentCyan.opacity(0.55), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Button {
                viewModel.equipCurrentLoadout()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 12))
                    Text("穿戴出战")
                        .font(.system(size: 12, weight: .black))
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(RPGTheme.accentGold)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: RPGTheme.accentGold.opacity(0.32), radius: 8, y: 3)
            }
        }
    }

    // MARK: - 6. 养护告警条 & 空库引导

    @ViewBuilder
    private var maintenanceAlertPill: some View {
        if summary.needsWashCount > 0 || summary.lowDurabilityCount > 0 {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(RPGTheme.accentGold)
                Text("养护提醒：\(summary.needsWashCount) 件待清洗 · \(summary.lowDurabilityCount) 件耐久低于 40%")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(RPGTheme.textSecondary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(RPGTheme.accentGold.opacity(0.10))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(RPGTheme.accentGold.opacity(0.30), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var emptyArmoryCallout: some View {
        VStack(spacing: 12) {
            Text("角色装备槽空着呢")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            Text("点击上方「+」录入你的外套、裤子或鞋履，\n它们会直接穿到 3D 角色身上，并按天气为你智能配装。")
                .font(.system(size: 12))
                .foregroundStyle(RPGTheme.textSecondary)
                .multilineTextAlignment(.center)
            Button(action: onOpenAddGear) {
                Label("录入第一件装备", systemImage: "plus.circle.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(RPGTheme.accentGold)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .rpgCard(borderColor: RPGTheme.accentGold.opacity(0.35))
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
                                GearThumbnailView(item: current, size: 56, cornerRadius: 12)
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
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    viewModel.toggleLock(slot: slot, itemID: current.id)
                                } label: {
                                    Label(isLocked ? "已锁定" : "锁定", systemImage: isLocked ? "lock.fill" : "lock.open")
                                        .font(.system(size: 12, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(isLocked ? RPGTheme.accentGold.opacity(0.22) : RPGTheme.bgElevated)
                                        .foregroundStyle(isLocked ? RPGTheme.accentGold : RPGTheme.textPrimary)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                                        .background(RPGTheme.accentDanger.opacity(0.18))
                                        .foregroundStyle(RPGTheme.accentDanger)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                                    GearThumbnailView(item: item, size: 48, cornerRadius: 10)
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
