import SwiftUI
import ArmoryCore

/// 智能出装工作台（选择场景/风格 + 天气 HUD + 槽位锁定/替换/重抽 + 配色色带 + 评分拆解 + 收藏与一键穿戴）
struct OutfitBuilderView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var pickingSlot: GearSlot?
    @State private var showSaveDialog = false
    @State private var saveName = ""
    @State private var showSavedList = false
    @State private var detailItem: GearItem?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                WeatherBannerView(viewModel: viewModel)
                controlsCard
                if let rec = viewModel.currentRecommendation {
                    planTabs
                    scoreCard(rec)
                    HarmonyRibbonView(harmony: rec.harmony)
                    slotsSection(rec)
                    reasoningSection(rec)
                    bottomActions(rec)
                } else {
                    emptyRecommendation
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(RPGTheme.bgPrimary.ignoresSafeArea())
        .navigationTitle("智能出装工坊")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showSavedList = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "bookmark.fill")
                        Text("\(viewModel.savedLoadouts.count)")
                            .font(.caption.monospacedDigit())
                    }
                    .foregroundStyle(RPGTheme.accentGold)
                }
            }
        }
        .sheet(item: $pickingSlot) { slot in
            SlotPickerSheet(viewModel: viewModel, slot: slot)
        }
        .sheet(isPresented: $showSavedList) {
            SavedLoadoutsView(viewModel: viewModel)
        }
        .sheet(item: $detailItem) { item in
            GearDetailView(viewModel: viewModel, itemID: item.id)
        }
        .alert("收藏当前套装", isPresented: $showSaveDialog) {
            TextField("套装名称（如 雨夜通勤战甲）", text: $saveName)
            Button("取消", role: .cancel) {}
            Button("保存") {
                viewModel.saveCurrentLoadout(name: saveName)
                saveName = ""
            }
        }
    }

    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("出行场景")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(RPGTheme.textMuted)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(OutfitScene.allCases) { scene in
                        Button {
                            viewModel.selectedScene = scene
                            viewModel.manualOverrides = [:]
                            viewModel.recomputeRecommendations()
                        } label: {
                            Label(scene.displayName, systemImage: scene.sfSymbol)
                                .font(.system(size: 12, weight: viewModel.selectedScene == scene ? .bold : .medium))
                                .foregroundStyle(viewModel.selectedScene == scene ? .black : RPGTheme.textSecondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(viewModel.selectedScene == scene ? RPGTheme.accentGold : RPGTheme.bgElevated)
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            HStack {
                Menu {
                    Button("不限风格") {
                        viewModel.preferredStyle = nil
                        viewModel.recomputeRecommendations()
                    }
                    ForEach(GearStyle.allCases) { style in
                        Button(style.displayName) {
                            viewModel.preferredStyle = style
                            viewModel.recomputeRecommendations()
                        }
                    }
                } label: {
                    Label("风格：\(viewModel.preferredStyle?.displayName ?? "不限")", systemImage: "sparkles")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(RPGTheme.accentViolet)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RPGTheme.accentViolet.opacity(0.14))
                        .clipShape(Capsule())
                }

                Spacer()

                Toggle("避开待洗", isOn: $viewModel.excludeNeedsWash)
                    .font(.system(size: 12))
                    .tint(RPGTheme.accentCyan)
                    .fixedSize()
                    .onChange(of: viewModel.excludeNeedsWash) { _, _ in
                        viewModel.recomputeRecommendations()
                    }
            }
        }
        .padding(12)
        .rpgCard()
    }

    @ViewBuilder
    private var planTabs: some View {
        if viewModel.recommendations.count > 1 {
            HStack(spacing: 8) {
                ForEach(Array(viewModel.recommendations.enumerated()), id: \.offset) { idx, rec in
                    let isSelected = idx == viewModel.selectedRecommendationIndex
                    Button {
                        viewModel.selectedRecommendationIndex = idx
                        viewModel.manualOverrides = [:]
                    } label: {
                        VStack(spacing: 2) {
                            Text(idx == 0 ? "方案 A" : (idx == 1 ? "方案 B" : "方案 C"))
                                .font(.system(size: 11, weight: .bold))
                            Text("\(Int(rec.breakdown.totalScore.rounded()))分")
                                .font(.system(size: 10).monospacedDigit())
                        }
                        .foregroundStyle(isSelected ? .black : RPGTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(isSelected ? RPGTheme.accentGold : RPGTheme.bgCard)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
    }

    private func scoreCard(_ rec: OutfitRecommendation) -> some View {
        let b = rec.breakdown
        return VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(rec.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Text("舒适区间 \(b.comfortRangeText) · 总重 \(ArmoryFormat.weight(b.totalWeightGrams)) · 战力 \(b.totalPowerScore)")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(RPGTheme.textSecondary)
                }
                Spacer()
                Text("\(Int(b.totalScore.rounded()))")
                    .font(.system(size: 30, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(RPGTheme.accentGold)
            }

            HStack(spacing: 8) {
                scorePill("天气匹配", b.weatherMatch, RPGTheme.accentCyan)
                scorePill("色彩和谐", b.colorHarmony, RPGTheme.accentViolet)
                scorePill("场景契合", b.sceneFit, RPGTheme.accentGold)
                scorePill("耐久健康", b.durabilityHealth, RPGTheme.accentEmerald)
            }
        }
        .padding(14)
        .rpgCard(borderColor: RPGTheme.accentGold.opacity(0.32))
    }

    private func scorePill(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(Int(value.rounded()))")
                .font(.system(size: 13, weight: .heavy).monospacedDigit())
                .foregroundStyle(color)
            Text(title)
                .font(.system(size: 9))
                .foregroundStyle(RPGTheme.textMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(RPGTheme.bgElevated)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func slotsSection(_ rec: OutfitRecommendation) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("已配槽位（点击锁定或替换）")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Spacer()
                if !viewModel.lockedSlots.isEmpty {
                    Button("清空锁定") {
                        viewModel.lockedSlots = [:]
                        viewModel.manualOverrides = [:]
                        viewModel.recomputeRecommendations()
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(RPGTheme.accentCyan)
                }
            }

            ForEach(rec.orderedSlots) { slot in
                if let id = rec.itemIDsBySlot[slot], let item = viewModel.item(for: id) {
                    slotRow(slot: slot, item: item)
                }
            }
        }
    }

    private func slotRow(slot: GearSlot, item: GearItem) -> some View {
        let isLocked = viewModel.lockedSlots[slot] == item.id
        return HStack(spacing: 12) {
            Button {
                detailItem = item
            } label: {
                GearThumbnailView(item: item, size: 54, cornerRadius: 10)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(slot.displayName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(RPGTheme.accentGold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(RPGTheme.accentGold.opacity(0.14))
                        .clipShape(Capsule())
                    RarityBadge(rarity: item.rarity)
                }
                Text(item.displayTitle)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    ColorSwatchBadge(color: item.primaryColor)
                    Text(item.tempRange.displayText)
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(RPGTheme.accentCyan)
                }
            }
            Spacer(minLength: 4)

            VStack(spacing: 6) {
                Button {
                    viewModel.toggleLock(slot: slot, itemID: item.id)
                } label: {
                    Image(systemName: isLocked ? "lock.fill" : "lock.open")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(isLocked ? RPGTheme.accentGold : RPGTheme.textMuted)
                        .frame(width: 30, height: 30)
                        .background(isLocked ? RPGTheme.accentGold.opacity(0.16) : RPGTheme.bgElevated)
                        .clipShape(Circle())
                }
                Button {
                    pickingSlot = slot
                } label: {
                    Text("替换")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(RPGTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RPGTheme.bgElevated)
                        .clipShape(Capsule())
                }
            }
        }
        .padding(10)
        .rpgCard(borderColor: isLocked ? RPGTheme.accentGold.opacity(0.55) : RPGTheme.borderSubtle)
    }

    private func reasoningSection(_ rec: OutfitRecommendation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("配装解析")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            ForEach(rec.reasons, id: \.self) { reason in
                Label(reason, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(RPGTheme.accentEmerald)
            }
            ForEach(rec.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(RPGTheme.accentGold)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .rpgCard()
    }

    private func bottomActions(_ rec: OutfitRecommendation) -> some View {
        VStack(spacing: 10) {
            Button {
                viewModel.equipCurrentLoadout()
            } label: {
                Label("穿戴这套出战（自动结算耐久与 CPW）", systemImage: "checkmark.shield.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(RPGTheme.accentGold)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            HStack(spacing: 10) {
                Button {
                    viewModel.rerollLoadout()
                } label: {
                    Label("重抽搭配", systemImage: "dice.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(RPGTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(RPGTheme.bgElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                Button {
                    saveName = rec.harmony.paletteLabel
                    showSaveDialog = true
                } label: {
                    Label("收藏套装", systemImage: "bookmark.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(RPGTheme.accentCyan)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(RPGTheme.bgElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    private var emptyRecommendation: some View {
        VStack(spacing: 10) {
            Image(systemName: "tshirt")
                .font(.system(size: 40))
                .foregroundStyle(RPGTheme.textMuted)
            Text("暂无足够的可出战装备")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(RPGTheme.textSecondary)
            Text("请先在装备库中录入衣物，或关闭「避开待洗」筛选。")
                .font(.caption)
                .foregroundStyle(RPGTheme.textMuted)
        }
        .padding(40)
    }
}
