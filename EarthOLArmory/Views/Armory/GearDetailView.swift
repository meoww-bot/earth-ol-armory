import SwiftUI
import ArmoryCore

/// 装备详情页（六维雷达图 + 绿字词条 + 耐久与回本面板 + 穿戴/清洗/保养/编辑/时间线）
struct GearDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel
    let itemID: UUID

    @State private var showEditSheet = false
    @State private var showAutoImagePicker = false
    @State private var showRepairDialog = false
    @State private var repairCostText = "0"
    @State private var showDeleteConfirm = false
    @State private var pendingResetAction: ResetKind?

    private enum ResetKind: Identifiable {
        case wear, wash, all
        var id: Int { hashValue }
        var title: String {
            switch self {
            case .wear: return "重置穿着记录？"
            case .wash: return "重置清洗记录？"
            case .all: return "重置全部记录与耐久？"
            }
        }
        var message: String {
            switch self {
            case .wear: return "将清空该装备的所有穿着日志。"
            case .wash: return "将清零距上次清洗计数并清空清洗/拒水保养日志。"
            case .all: return "将清空全部穿着与养护日志，并将耐久恢复至 100%。"
            }
        }
    }

    private var item: GearItem? {
        viewModel.item(for: itemID)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let item {
                    content(item)
                } else {
                    Text("装备不存在").foregroundStyle(RPGTheme.textMuted)
                }
            }
            .background(RPGTheme.bgPrimary.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                if let item {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button {
                                showEditSheet = true
                            } label: {
                                Label("编辑装备", systemImage: "pencil")
                            }
                            Button {
                                showAutoImagePicker = true
                            } label: {
                                Label("自动获取图片", systemImage: "sparkles")
                            }
                            Divider()
                            Button {
                                pendingResetAction = .wear
                            } label: {
                                Label("重置穿着记录", systemImage: "arrow.counterclockwise")
                            }
                            Button {
                                pendingResetAction = .wash
                            } label: {
                                Label("重置清洗记录", systemImage: "bubbles.and.sparkles")
                            }
                            Button {
                                pendingResetAction = .all
                            } label: {
                                Label("重置全部记录与耐久", systemImage: "gobackward")
                            }
                            Divider()
                            Button(role: .destructive) {
                                showDeleteConfirm = true
                            } label: {
                                Label("删除装备", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundStyle(RPGTheme.accentGold)
                        }
                    }
                }
            }
            .sheet(isPresented: $showEditSheet) {
                if let item {
                    NavigationStack {
                        ManualGearFormView(
                            viewModel: viewModel,
                            editingItem: item,
                            onComplete: { showEditSheet = false }
                        )
                    }
                }
            }
            .sheet(isPresented: $showAutoImagePicker) {
                if let item {
                    AutoImagePickerSheet(item: item) { image, urlString in
                        applyAutoFetchedImage(image, remoteURL: urlString, to: item)
                    }
                }
            }
            .alert("确定删除这件装备吗？", isPresented: $showDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    if let item {
                        viewModel.deleteGear(item)
                        dismiss()
                    }
                }
            }
            .alert("记录保养/维修费用", isPresented: $showRepairDialog) {
                TextField("花费（元，可填 0）", text: $repairCostText)
                    .keyboardType(.decimalPad)
                Button("取消", role: .cancel) {}
                Button("确认修复") {
                    let cost = Double(repairCostText) ?? 0
                    viewModel.performMaintenance(itemID: itemID, action: .repair, cost: cost)
                }
            }
            .alert(item: $pendingResetAction) { kind in
                Alert(
                    title: Text(kind.title),
                    message: Text(kind.message),
                    primaryButton: .destructive(Text("确认重置")) {
                        switch kind {
                        case .wear: viewModel.resetWearLogs(itemID: itemID)
                        case .wash: viewModel.resetWashLogs(itemID: itemID)
                        case .all: viewModel.resetAllRecords(itemID: itemID)
                        }
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            }
        }
        .preferredColorScheme(.dark)
    }

    private func content(_ item: GearItem) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                heroHeader(item)
                actionButtons(item)
                radarCard(item)
                durabilityCard(item)
                economyCard(item)
                if !item.perks.isEmpty {
                    perksCard(item)
                }
                specsCard(item)
                if !item.wearLogs.isEmpty || !item.maintenanceLogs.isEmpty {
                    timelineCard(item)
                }
            }
            .padding(16)
        }
    }

    private func heroHeader(_ item: GearItem) -> some View {
        let hasPhoto = (item.imageFileName != nil)
            || (item.bundledImageName != nil)
            || (item.primaryColor.bundledImageName != nil)
            || (item.remoteImageURL != nil)
        return HStack(spacing: 14) {
            Button {
                showAutoImagePicker = true
            } label: {
                ZStack(alignment: .bottom) {
                    GearThumbnailView(item: item, size: 96, cornerRadius: 16)
                    if !hasPhoto {
                        HStack(spacing: 3) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 9, weight: .bold))
                            Text("自动配图")
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .foregroundStyle(.black)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(RPGTheme.accentGold)
                        .clipShape(Capsule())
                        .padding(.bottom, 6)
                    }
                }
            }
            .buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    RarityBadge(rarity: item.rarity, showEnglish: true)
                    Text(item.status.displayName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(item.status.color)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(item.status.color.opacity(0.15))
                        .clipShape(Capsule())
                }
                if !item.brand.isEmpty {
                    Text(item.brand)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(RPGTheme.textSecondary)
                }
                Text(item.name)
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(RPGTheme.textPrimary)
                HStack(spacing: 8) {
                    ColorSwatchBadge(color: item.primaryColor)
                    Text("战力 \(item.powerScore)")
                        .font(.system(size: 12, weight: .black).monospacedDigit())
                        .foregroundStyle(RPGTheme.accentGold)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .rpgCard(borderColor: item.rarity.color.opacity(0.55), lineWidth: 1.4, glow: item.rarity >= .epic)
    }

    private func applyAutoFetchedImage(_ image: UIImage, remoteURL: String, to item: GearItem) {
        var updated = item
        if let saved = ImageStorage.save(image, preferredName: item.imageFileName) {
            updated.imageFileName = saved
            updated.bundledImageName = nil
        }
        updated.remoteImageURL = remoteURL
        viewModel.updateGear(updated)
        viewModel.showToast("已更新装备图片")
    }

    private func actionButtons(_ item: GearItem) -> some View {
        HStack(spacing: 8) {
            Button {
                viewModel.recordSingleWear(itemID: item.id)
            } label: {
                Label("穿一次", systemImage: "tshirt.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RPGTheme.accentGold)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Button {
                viewModel.performMaintenance(itemID: item.id, action: .wash)
            } label: {
                Label("清洗", systemImage: "bubbles.and.sparkles.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(RPGTheme.accentCyan)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RPGTheme.bgElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Button {
                repairCostText = "0"
                showRepairDialog = true
            } label: {
                Label("保养修复", systemImage: "wrench.and.screwdriver.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(RPGTheme.accentEmerald)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RPGTheme.bgElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    private func radarCard(_ item: GearItem) -> some View {
        VStack(spacing: 8) {
            HStack {
                Text("六维战斗属性")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Spacer()
                Text("温区 \(item.tempRange.displayText)")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(RPGTheme.accentCyan)
            }
            StatRadarChart(stats: item.stats, accentColor: item.rarity.color, size: 210)
            HStack {
                Text("热阻贡献 \(String(format: "%.2f", item.estimatedCLO)) CLO")
                Spacer()
                Text("防水等级：\(item.waterproofLevel.displayName)")
            }
            .font(.system(size: 11))
            .foregroundStyle(RPGTheme.textMuted)
        }
        .padding(14)
        .rpgCard()
    }

    private func durabilityCard(_ item: GearItem) -> some View {
        let remaining = DurabilityEngine.estimatedRemainingWears(for: item)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("耐久与养护")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Spacer()
                Text("预计还能穿 \(remaining) 次")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(RPGTheme.textSecondary)
            }
            DurabilityBar(percentage: item.durabilityPercentage, height: 8, showLabel: true)
            HStack {
                metricBox(title: "持续持有", value: item.ownedDurationText)
                metricBox(title: "距上次清洗", value: "\(item.wearsSinceWash)/\(item.washIntervalWears) 次", highlight: item.needsWash)
                metricBox(title: "材质", value: item.material.displayName)
            }
            Text("💡 养护建议：\(item.material.careTip)")
                .font(.system(size: 11))
                .foregroundStyle(RPGTheme.textSecondary)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RPGTheme.bgElevated)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(14)
        .rpgCard()
    }

    private func economyCard(_ item: GearItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("购入档案与持续时间")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Spacer()
                Text("已持有 \(item.ownedDurationText)")
                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                    .foregroundStyle(RPGTheme.accentCyan)
            }
            HStack {
                metricBox(title: "实付价格", value: ArmoryFormat.currency(item.purchasePrice, code: item.currency))
                metricBox(title: "购入时间", value: ArmoryFormat.shortDate(item.purchaseDate))
                metricBox(title: "持续时长", value: item.ownedDurationText)
            }
            if !item.purchaseChannel.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.accentGold)
                    Text("购入地点：\(item.purchaseChannel)")
                        .font(.system(size: 12))
                        .foregroundStyle(RPGTheme.textSecondary)
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .rpgCard()
    }

    private func perksCard(_ item: GearItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("装备特殊词条")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            ForEach(item.perks) { perk in
                HStack {
                    Image(systemName: "sparkle")
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.accentEmerald)
                    Text(perk.displayName)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(RPGTheme.accentEmerald)
                    Spacer()
                    Text(perk.effectText)
                        .font(.system(size: 11))
                        .foregroundStyle(RPGTheme.textSecondary)
                }
                .padding(.vertical, 4)
            }
        }
        .padding(14)
        .rpgCard()
    }

    private func specsCard(_ item: GearItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("装备档案")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            specRow("槽位", item.slot.displayName)
            if !item.modelCode.isEmpty { specRow("货号/型号", item.modelCode) }
            if !item.fabricDetail.isEmpty { specRow("面料详情", item.fabricDetail) }
            specRow("尺码 / 重量", "\(item.size) / \(ArmoryFormat.weight(item.weightGrams))")
            specRow("存放位置", item.storageLocation)
            specRow("风格", item.styles.map(\.displayName).joined(separator: " · "))
            specRow("场景", item.scenes.map(\.displayName).joined(separator: " · "))
            if let urlStr = item.sourceURL, let url = URL(string: urlStr) {
                HStack {
                    Text("官网来源")
                        .font(.system(size: 12))
                        .foregroundStyle(RPGTheme.textMuted)
                    Spacer()
                    Link("打开官网页面 ↗", destination: url)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(RPGTheme.accentCyan)
                }
            }
            if !item.notes.isEmpty {
                Text(item.notes)
                    .font(.system(size: 12))
                    .foregroundStyle(RPGTheme.textSecondary)
                    .padding(.top, 4)
            }
        }
        .padding(14)
        .rpgCard()
    }

    private func timelineCard(_ item: GearItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("近期记录")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(RPGTheme.textPrimary)
            ForEach(item.wearLogs.prefix(4)) { log in
                HStack {
                    Text("穿戴 · \(log.scene.displayName)")
                        .font(.system(size: 12))
                        .foregroundStyle(RPGTheme.textPrimary)
                    Spacer()
                    Text("\(String(format: "%.2f", log.durabilityDelta)) 耐久 · \(ArmoryFormat.relativeDate(log.date))")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(RPGTheme.textMuted)
                }
            }
            ForEach(item.maintenanceLogs.prefix(4)) { log in
                HStack {
                    Text(log.action.displayName)
                        .font(.system(size: 12))
                        .foregroundStyle(RPGTheme.accentEmerald)
                    Spacer()
                    Text("+\(String(format: "%.1f", log.durabilityRestored)) · \(ArmoryFormat.relativeDate(log.date))")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(RPGTheme.textMuted)
                }
            }
        }
        .padding(14)
        .rpgCard()
    }

    private func metricBox(title: String, value: String, highlight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(RPGTheme.textMuted)
            Text(value)
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .foregroundStyle(highlight ? RPGTheme.accentGold : RPGTheme.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(RPGTheme.bgElevated)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func specRow(_ key: String, _ value: String) -> some View {
        HStack {
            Text(key)
                .font(.system(size: 12))
                .foregroundStyle(RPGTheme.textMuted)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(RPGTheme.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
}
