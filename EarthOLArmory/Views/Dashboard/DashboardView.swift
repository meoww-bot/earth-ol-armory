import SwiftUI
import ArmoryCore

/// 总览面板（角色状态 + 实时天气 HUD + 今日推荐出装 + 养护告警）
struct DashboardView: View {
    @ObservedObject var viewModel: AppViewModel
    var onJumpToBuilder: () -> Void
    var onOpenAddGear: () -> Void
    @State private var selectedItem: GearItem?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerCard
                WeatherBannerView(viewModel: viewModel)
                if viewModel.items.isEmpty {
                    emptyArmoryCard
                } else {
                    alertStrip
                    quickLoadoutCard
                    recentHighlights
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(RPGTheme.bgPrimary.ignoresSafeArea())
        .navigationTitle("地球OL · 装备库")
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
        .sheet(item: $selectedItem) { item in
            GearDetailView(viewModel: viewModel, itemID: item.id)
        }
    }

    private var headerCard: some View {
        let summary = viewModel.summary
        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [RPGTheme.accentGold.opacity(0.32), RPGTheme.bgElevated], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 58, height: 58)
                    .overlay(Circle().strokeBorder(RPGTheme.accentGold.opacity(0.75), lineWidth: 2))
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(RPGTheme.accentGold)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(viewModel.authManager.account?.anonymousHandle ?? "冒险者")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Text("LV.\(max(1, summary.activeItems / 2 + 1))")
                        .font(.system(size: 10, weight: .black).monospacedDigit())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(RPGTheme.accentGold)
                        .foregroundStyle(.black)
                        .clipShape(Capsule())
                }
                Text("总战力 \(summary.totalPowerScore) · 现役 \(summary.activeItems) 件 · 总值 \(ArmoryFormat.cny(summary.totalValueCNY))")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(RPGTheme.textSecondary)
                Text("平均耐久 \(Int(summary.averageDurability.rounded()))% · 平均持有 \(summary.averageOwnedDays) 天")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(RPGTheme.textMuted)
            }
            Spacer()
        }
        .padding(14)
        .rpgCard()
    }

    @ViewBuilder
    private var alertStrip: some View {
        let summary = viewModel.summary
        if summary.needsWashCount > 0 || summary.lowDurabilityCount > 0 {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(RPGTheme.accentGold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("装备养护提醒")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Text("\(summary.needsWashCount) 件待清洗 · \(summary.lowDurabilityCount) 件耐久低于 40%")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.textSecondary)
                }
                Spacer()
                Text("查看详情")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(RPGTheme.accentGold)
            }
            .padding(12)
            .background(RPGTheme.accentGold.opacity(0.10))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(RPGTheme.accentGold.opacity(0.35), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    @ViewBuilder
    private var quickLoadoutCard: some View {
        if let rec = viewModel.currentRecommendation {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("今日智能出装")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(RPGTheme.textPrimary)
                        Text("\(viewModel.selectedScene.displayName) · 舒适区间 \(rec.breakdown.comfortRangeText)")
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(RPGTheme.textSecondary)
                    }
                    Spacer()
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(Int(rec.breakdown.totalScore.rounded()))")
                            .font(.system(size: 24, weight: .heavy, design: .rounded).monospacedDigit())
                            .foregroundStyle(RPGTheme.accentGold)
                        Text("分")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(RPGTheme.textMuted)
                    }
                }

                // 色带与槽位缩略图条
                HarmonyRibbonView(harmony: rec.harmony)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(rec.orderedSlots) { slot in
                            if let id = rec.itemIDsBySlot[slot], let item = viewModel.item(for: id) {
                                Button {
                                    selectedItem = item
                                } label: {
                                    VStack(spacing: 5) {
                                        GearThumbnailView(item: item, size: 62, cornerRadius: 12)
                                        Text(slot.shortName)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(RPGTheme.textMuted)
                                        Text(item.name)
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(RPGTheme.textPrimary)
                                            .lineLimit(1)
                                            .frame(width: 68)
                                    }
                                }
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        viewModel.equipCurrentLoadout()
                    } label: {
                        Label("一键穿戴出战", systemImage: "checkmark.shield.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(RPGTheme.accentGold)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    Button {
                        onJumpToBuilder()
                    } label: {
                        Text("调整搭配")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(RPGTheme.textPrimary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .background(RPGTheme.bgElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
            .padding(14)
            .rpgCard(borderColor: RPGTheme.accentGold.opacity(0.32), glow: true)
        }
    }

    private var emptyArmoryCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "backpack.fill")
                .font(.system(size: 40))
                .foregroundStyle(RPGTheme.accentGold)
            Text("你的装备库还是空的")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            Text("先录入几件常穿的衣服、裤子或鞋子，\n就能结合当前天气为你智能出装和配色。")
                .font(.system(size: 12))
                .foregroundStyle(RPGTheme.textSecondary)
                .multilineTextAlignment(.center)
            Button(action: onOpenAddGear) {
                Label("录入第一件装备", systemImage: "plus.circle.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(RPGTheme.accentGold)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
        .rpgCard(borderColor: RPGTheme.accentGold.opacity(0.32))
    }

    private var recentHighlights: some View {
        let topPower = viewModel.items
            .filter { $0.status != .retired }
            .sorted { $0.powerScore > $1.powerScore }
            .prefix(4)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("高战力镇库装备")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Spacer()
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(topPower)) { item in
                    Button {
                        selectedItem = item
                    } label: {
                        GearCardView(item: item)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
