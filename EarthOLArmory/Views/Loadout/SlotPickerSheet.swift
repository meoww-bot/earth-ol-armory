import SwiftUI
import ArmoryCore

/// 手动替换单个槽位的装备（附带与当前套装的配色和谐度预览）
struct SlotPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: AppViewModel
    let slot: GearSlot

    var candidates: [GearItem] {
        viewModel.items.filter { $0.slot == slot && $0.status.canEquip }
    }

    var otherEquipped: [GearItem] {
        guard let rec = viewModel.currentRecommendation else { return [] }
        return rec.itemIDsBySlot
            .filter { $0.key != slot }
            .compactMap { viewModel.item(for: $0.value) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(candidates) { item in
                    let harmonyScore = ColorHarmonyEngine.candidateColorScore(candidate: item, existing: otherEquipped)
                    Button {
                        viewModel.overrideSlot(slot, with: item.id)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            GearThumbnailView(item: item, size: 50, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.displayTitle)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(RPGTheme.textPrimary)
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
            .scrollContentBackground(.hidden)
            .background(RPGTheme.bgPrimary.ignoresSafeArea())
            .navigationTitle("替换 · \(slot.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
