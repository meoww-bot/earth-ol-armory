import SwiftUI
import ArmoryCore

/// 首次启动欢迎引导页（内置只读示例数据预览，不会写入用户真实装备库）
struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var currentPage = 0

    // 只读预览数据（仅用于欢迎页展示，不落盘）
    private let previewItems: [GearItem] = DemoData.starterInventory()
    private var heroItem: GearItem { previewItems[0] }
    private var previewRecommendation: OutfitRecommendation? {
        OutfitRecommender.recommend(
            inventory: previewItems,
            request: OutfitRecommender.Request(weather: WeatherSnapshot.demo(cityName: "上海 · 示例天气"), scene: .commute),
            count: 1
        ).first
    }

    var body: some View {
        ZStack {
            RPGTheme.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // 顶部跳过按钮
                HStack {
                    Spacer()
                    if currentPage < 3 {
                        Button("跳过") {
                            onFinish()
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(RPGTheme.textMuted)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .frame(height: 36)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    radarPreviewPage.tag(1)
                    loadoutPreviewPage.tag(2)
                    intakeReadyPage.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .interactive))

                // 底部主按钮
                VStack(spacing: 10) {
                    Button {
                        if currentPage < 3 {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                currentPage += 1
                            }
                        } else {
                            onFinish()
                        }
                    } label: {
                        Text(currentPage < 3 ? "下一步" : "开始创建我的空装备库")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RPGTheme.accentGold)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    Text("以上示例仅作功能预览，不会写入你的装备库")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.textMuted)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 22)
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Page 1: 欢迎
    private var welcomePage: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(RadialGradient(
                        colors: [RPGTheme.accentGold.opacity(0.35), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 95
                    ))
                    .frame(width: 190, height: 190)

                Circle()
                    .fill(RPGTheme.bgCard)
                    .frame(width: 112, height: 112)
                    .overlay(Circle().strokeBorder(RPGTheme.accentGold.opacity(0.85), lineWidth: 2))

                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundStyle(RPGTheme.accentGold)
            }

            VStack(spacing: 10) {
                Text("欢迎来到")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(RPGTheme.textSecondary)
                Text("地球 Online · 装备库")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(RPGTheme.textPrimary)
                Text("把你的衣柜变成 RPG 背包。\n追踪每件装备的属性、耐久与单次成本，\n结合实时天气智能出装搭配。")
                    .font(.system(size: 14))
                    .foregroundStyle(RPGTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            HStack(spacing: 10) {
                featureChip(icon: "sparkles", text: "六维属性", color: RPGTheme.accentGold)
                featureChip(icon: "cloud.rain.fill", text: "实时天气", color: RPGTheme.accentCyan)
                featureChip(icon: "paintpalette.fill", text: "配色引擎", color: RPGTheme.accentViolet)
            }
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Page 2: 装备属性雷达预览
    private var radarPreviewPage: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text("示例预览 · 装备档案与耐久")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(RPGTheme.accentGold)
                    Text("像看 RPG 装备一样看衣服")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Text("六维战斗属性、特殊词条、耐久度、温区与持有时长一目了然")
                        .font(.system(size: 12))
                        .foregroundStyle(RPGTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 10)

                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        GearThumbnailView(item: heroItem, size: 64, cornerRadius: 12)
                        VStack(alignment: .leading, spacing: 4) {
                            RarityBadge(rarity: heroItem.rarity, showEnglish: true)
                            Text(heroItem.displayTitle)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(RPGTheme.textPrimary)
                            Text("温区 \(heroItem.tempRange.displayText) · 战力 \(heroItem.powerScore)")
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(RPGTheme.accentCyan)
                        }
                        Spacer(minLength: 0)
                    }

                    StatRadarChart(stats: heroItem.stats, accentColor: heroItem.rarity.color, size: 175)

                    DurabilityBar(percentage: heroItem.durabilityPercentage, height: 6, showLabel: true)

                    HStack {
                        previewPill("实付 \(ArmoryFormat.cny(heroItem.purchasePrice))", color: RPGTheme.textPrimary)
                        Spacer()
                        previewPill("持续 \(heroItem.ownedDurationText)", color: RPGTheme.accentEmerald)
                        Spacer()
                        previewPill(heroItem.purchaseChannel.isEmpty ? "专柜购入" : heroItem.purchaseChannel, color: RPGTheme.accentGold)
                    }
                }
                .padding(16)
                .rpgCard(borderColor: heroItem.rarity.color.opacity(0.5), lineWidth: 1.3, glow: true)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Page 3: 智能出装与配色预览
    private var loadoutPreviewPage: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text("示例预览 · 智能出装工坊")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(RPGTheme.accentCyan)
                    Text("天气 + 配色，自动配好今日穿搭")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Text("按三层穿衣热阻（CLO）与 HSV 色彩和谐度实时评分")
                        .font(.system(size: 12))
                        .foregroundStyle(RPGTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 10)

                if let rec = previewRecommendation {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Label("上海 · 11°C 小雨微风", systemImage: "cloud.drizzle.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(RPGTheme.accentCyan)
                                Text("舒适区间 \(rec.breakdown.comfortRangeText) · 综合评分")
                                    .font(.system(size: 11).monospacedDigit())
                                    .foregroundStyle(RPGTheme.textMuted)
                            }
                            Spacer()
                            Text("\(Int(rec.breakdown.totalScore.rounded()))")
                                .font(.system(size: 30, weight: .heavy, design: .rounded).monospacedDigit())
                                .foregroundStyle(RPGTheme.accentGold)
                        }

                        HarmonyRibbonView(harmony: rec.harmony)

                        let byId = Dictionary(uniqueKeysWithValues: previewItems.map { ($0.id, $0) })
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(rec.orderedSlots.prefix(6)) { slot in
                                if let id = rec.itemIDsBySlot[slot], let item = byId[id] {
                                    VStack(spacing: 4) {
                                        GearThumbnailView(item: item, size: 58, cornerRadius: 11)
                                        Text(slot.shortName)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(RPGTheme.accentGold)
                                        Text(item.name)
                                            .font(.system(size: 9, weight: .medium))
                                            .foregroundStyle(RPGTheme.textPrimary)
                                            .lineLimit(1)
                                    }
                                }
                            }
                        }

                        ForEach(rec.reasons.prefix(2), id: \.self) { reason in
                            Label(reason, systemImage: "checkmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(RPGTheme.accentEmerald)
                        }
                    }
                    .padding(14)
                    .rpgCard(borderColor: RPGTheme.accentCyan.opacity(0.4))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Page 4: 三种录入方式
    private var intakeReadyPage: some View {
        VStack(spacing: 20) {
            Spacer()
            VStack(spacing: 6) {
                Text("准备就绪")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(RPGTheme.accentEmerald)
                Text("三种方式快速录入装备")
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundStyle(RPGTheme.textPrimary)
                Text("你的装备库初始为空，随时添加属于你的真实衣物")
                    .font(.system(size: 12))
                    .foregroundStyle(RPGTheme.textSecondary)
            }

            VStack(spacing: 12) {
                methodRow(
                    icon: "camera.fill",
                    title: "拍照 / 相册手动录入",
                    detail: "自动提取衣物中心主色调，支持关键词一键估算六维属性",
                    color: RPGTheme.accentGold
                )
                methodRow(
                    icon: "magnifyingglass",
                    title: "名称资料搜索",
                    detail: "内置 30+ 始祖鸟/巴塔/萨洛蒙/优衣库等经典装备百科",
                    color: RPGTheme.accentCyan
                )
                methodRow(
                    icon: "link",
                    title: "官网链接导入",
                    detail: "解析官网 JSON-LD / OpenGraph 价格、图片与规格参数",
                    color: RPGTheme.accentEmerald
                )
            }
            Spacer()
        }
        .padding(.horizontal, 20)
    }

    private func featureChip(icon: String, text: String, color: Color) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }

    private func previewPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold).monospacedDigit())
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RPGTheme.bgElevated)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func methodRow(icon: String, title: String, detail: String, color: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(color.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(RPGTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .rpgCard()
    }
}
