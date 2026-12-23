import SwiftUI
import ArmoryCore

/// 颜色圆点与色名胶囊
struct ColorSwatchBadge: View {
    let color: GearColor
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color.swiftUIColor)
                .frame(width: compact ? 10 : 12, height: compact ? 10 : 12)
                .overlay(Circle().strokeBorder(.white.opacity(0.32), lineWidth: 1))
            if !compact {
                Text(color.name)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(RPGTheme.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, compact ? 4 : 8)
        .padding(.vertical, compact ? 2 : 4)
        .background(Color.white.opacity(compact ? 0.0 : 0.05))
        .clipShape(Capsule())
    }
}

/// 套装配色色带条
struct HarmonyRibbonView: View {
    let harmony: ColorHarmonyResult

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(harmony.paletteLabel, systemImage: "paintpalette.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RPGTheme.textPrimary)
                Text(harmony.ruleName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(RPGTheme.textMuted)
                Spacer()
                Text("\(Int(harmony.score.rounded())) 分")
                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                    .foregroundStyle(harmony.score >= 85 ? RPGTheme.accentEmerald : (harmony.score >= 68 ? RPGTheme.accentGold : RPGTheme.accentDanger))
            }

            if !harmony.swatches.isEmpty {
                HStack(spacing: 2) {
                    ForEach(Array(harmony.swatches.enumerated()), id: \.offset) { _, swatch in
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(swatch.swiftUIColor)
                            .frame(height: 16)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(.white.opacity(0.16), lineWidth: 0.5)
                            )
                    }
                }
            }

            Text(harmony.summary)
                .font(.system(size: 12))
                .foregroundStyle(RPGTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(RPGTheme.bgElevated)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
