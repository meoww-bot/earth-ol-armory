import SwiftUI
import ArmoryCore

/// 战力、资产、CPW 回本榜与色系分布统计页
struct ArmoryStatsView: View {
    @ObservedObject var viewModel: AppViewModel
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true
    @State private var showClearConfirm = false
    @State private var showOnboardingPreview = false
    @State private var showAISettings = false

    var body: some View {
        let summary = viewModel.summary

        ScrollView {
            VStack(spacing: 14) {
                AccountSyncCard(
                    viewModel: viewModel,
                    authManager: viewModel.authManager,
                    subscription: viewModel.subscriptionManager,
                    syncManager: viewModel.syncManager
                )
                kpiGrid(summary)
                championsCard(summary)
                rarityBreakdown(summary)
                colorDistribution(summary)
                slotBreakdown(summary)

                VStack(spacing: 10) {
                    Button {
                        showAISettings = true
                    } label: {
                        Label("AI 搜索接口设置（Keychain 安全存储）", systemImage: "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(RPGTheme.accentEmerald)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(RPGTheme.bgCard)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    Button {
                        showOnboardingPreview = true
                    } label: {
                        Label("预览欢迎引导页（含示例演示）", systemImage: "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(RPGTheme.accentGold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(RPGTheme.bgCard)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    Button {
                        hasCompletedOnboarding = false
                    } label: {
                        Label("重置首次启动标记（测试用）", systemImage: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(RPGTheme.accentCyan)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RPGTheme.bgCard)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("清空全部装备数据", systemImage: "trash")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(RPGTheme.accentDanger)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RPGTheme.bgCard)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .padding(16)
        }
        .background(RPGTheme.bgPrimary.ignoresSafeArea())
        .navigationTitle("数据与战力统计")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showOnboardingPreview) {
            OnboardingView {
                showOnboardingPreview = false
            }
        }
        .sheet(isPresented: $showAISettings) {
            AISettingsSheet()
        }
        .alert("确定清空全部装备数据吗？", isPresented: $showClearConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认清空", role: .destructive) {
                viewModel.clearAllData()
            }
        } message: {
            Text("这将删除本地所有已录入的装备、照片与收藏套装，且无法撤销。")
        }
    }

    private func kpiGrid(_ summary: ArmorySummary) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            kpiCard("装备库总值", ArmoryFormat.cny(summary.totalValueCNY), "含保养累计投入", RPGTheme.accentGold)
            kpiCard("总战力评分", "\(summary.totalPowerScore)", "\(summary.activeItems) 件现役装备", RPGTheme.accentViolet)
            kpiCard("平均持有时长", "\(summary.averageOwnedDays) 天", summary.longestOwnedItem.map { "最长 \($0.ownedDurationText)" } ?? "暂无装备", RPGTheme.accentCyan)
            kpiCard("平均耐久度", "\(Int(summary.averageDurability.rounded()))%", "\(summary.needsWashCount) 件待清洗", RPGTheme.accentEmerald)
        }
    }

    private func kpiCard(_ title: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(RPGTheme.textMuted)
            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(color)
            Text(sub)
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(RPGTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .rpgCard()
    }

    private func championsCard(_ summary: ArmorySummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("装备荣誉榜")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)

            if let hero = summary.highestPowerItem {
                HStack(spacing: 12) {
                    GearThumbnailView(item: hero, size: 46, cornerRadius: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("战力之王 · ⚡\(hero.powerScore)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(RPGTheme.accentGold)
                        Text(hero.displayTitle)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(RPGTheme.textPrimary)
                    }
                    Spacer()
                }
            }

            if let longest = summary.longestOwnedItem {
                HStack(spacing: 12) {
                    GearThumbnailView(item: longest, size: 46, cornerRadius: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("服役最久 · \(longest.ownedDurationText)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(RPGTheme.accentEmerald)
                        Text(longest.displayTitle + (longest.purchaseChannel.isEmpty ? "" : " · \(longest.purchaseChannel)"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(RPGTheme.textPrimary)
                    }
                    Spacer()
                }
            }
        }
        .padding(14)
        .rpgCard()
    }

    private func rarityBreakdown(_ summary: ArmorySummary) -> some View {
        let total = max(1, summary.activeItems)
        return VStack(alignment: .leading, spacing: 8) {
            Text("稀有度分布")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            ForEach(GearRarity.allCases.reversed()) { rarity in
                let count = summary.rarityCounts[rarity] ?? 0
                barRow(label: rarity.displayName, count: count, total: total, color: rarity.color)
            }
        }
        .padding(14)
        .rpgCard()
    }

    private func colorDistribution(_ summary: ArmorySummary) -> some View {
        let total = max(1, summary.activeItems)
        let sorted = summary.colorFamilyCounts.sorted { $0.value > $1.value }
        return VStack(alignment: .leading, spacing: 8) {
            Text("衣柜色系分布")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            ForEach(sorted, id: \.key) { family, count in
                barRow(label: family.displayName, count: count, total: total, color: RPGTheme.accentCyan)
            }
        }
        .padding(14)
        .rpgCard()
    }

    private func slotBreakdown(_ summary: ArmorySummary) -> some View {
        let total = max(1, summary.activeItems)
        return VStack(alignment: .leading, spacing: 8) {
            Text("槽位数量")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            ForEach(GearSlot.allCases) { slot in
                let count = summary.slotCounts[slot] ?? 0
                barRow(label: slot.displayName, count: count, total: total, color: RPGTheme.accentGold)
            }
        }
        .padding(14)
        .rpgCard()
    }

    private func barRow(label: String, count: Int, total: Int, color: Color) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(RPGTheme.textSecondary)
                .frame(width: 72, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.06))
                    Capsule().fill(color)
                        .frame(width: geo.size.width * CGFloat(Double(count) / Double(total)))
                }
            }
            .frame(height: 8)
            Text("\(count)")
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .foregroundStyle(RPGTheme.textPrimary)
                .frame(width: 24, alignment: .trailing)
        }
    }
}
