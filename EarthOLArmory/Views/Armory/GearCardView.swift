import SwiftUI
import ArmoryCore

/// 装备网格卡片（带稀有度边框、耐久血条、温区、颜色点和战力）
struct GearCardView: View {
    let item: GearItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                GearThumbnailView(item: item, size: 54, cornerRadius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    RarityBadge(rarity: item.rarity)
                    Text("⚡\(item.powerScore)")
                        .font(.system(size: 11, weight: .black).monospacedDigit())
                        .foregroundStyle(RPGTheme.accentGold)
                    ColorSwatchBadge(color: item.primaryColor, compact: true)
                }
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 2) {
                if !item.brand.isEmpty {
                    Text(item.brand)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(RPGTheme.textMuted)
                        .lineLimit(1)
                }
                Text(item.name)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                    .lineLimit(1)
            }

            HStack {
                Text(item.tempRange.displayText)
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(RPGTheme.accentCyan)
                Spacer()
                Text(ArmoryFormat.cny(item.costPerWearCNY) + "/次")
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(RPGTheme.textMuted)
            }

            DurabilityBar(percentage: item.durabilityPercentage, height: 5, showLabel: true)

            if item.needsWash || item.needsRepairWarning {
                HStack(spacing: 4) {
                    if item.needsWash {
                        statusTag("待洗", color: RPGTheme.accentCyan)
                    }
                    if item.needsRepairWarning {
                        statusTag("受损", color: RPGTheme.accentDanger)
                    }
                }
            }
        }
        .padding(11)
        .rpgCard(
            borderColor: item.rarity.color.opacity(item.rarity >= .epic ? 0.55 : 0.30),
            lineWidth: item.rarity == .legendary ? 1.5 : 1,
            glow: item.rarity == .legendary
        )
    }

    private func statusTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.16))
            .clipShape(Capsule())
    }
}
