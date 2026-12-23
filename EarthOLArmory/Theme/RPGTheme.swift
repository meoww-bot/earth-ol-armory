import SwiftUI
import ArmoryCore

enum RPGTheme {
    // 核心背景色阶
    static let bgPrimary = Color(hex: "#0B0E14")
    static let bgCard = Color(hex: "#131823")
    static let bgElevated = Color(hex: "#1B2231")
    static let borderSubtle = Color.white.opacity(0.08)

    // 强调色
    static let accentGold = Color(hex: "#F59E0B")
    static let accentCyan = Color(hex: "#38BDF8")
    static let accentEmerald = Color(hex: "#34D399")
    static let accentViolet = Color(hex: "#A78BFA")
    static let accentDanger = Color(hex: "#EF4444")

    // 文字色阶
    static let textPrimary = Color(hex: "#F1F5F9")
    static let textSecondary = Color(hex: "#94A3B8")
    static let textMuted = Color(hex: "#64748B")

    static let cardCornerRadius: CGFloat = 16
}

extension Color {
    init(hex: String) {
        let normalized = GearColor.normalizedHex(hex)
        let cleaned = String(normalized.dropFirst())
        let value = UInt32(cleaned, radix: 16) ?? 0x2B2E34
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

extension GearRarity {
    var color: Color { Color(hex: hexColor) }
}

extension GearStatus {
    var color: Color { Color(hex: hexColor) }
}

extension DurabilityGrade {
    var color: Color { Color(hex: hexColor) }
}

extension GearColor {
    var swiftUIColor: Color { Color(hex: hex) }
}

struct RPGCardModifier: ViewModifier {
    var borderColor: Color = RPGTheme.borderSubtle
    var lineWidth: CGFloat = 1
    var glow: Bool = false

    func body(content: Content) -> some View {
        content
            .background(RPGTheme.bgCard)
            .clipShape(RoundedRectangle(cornerRadius: RPGTheme.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: RPGTheme.cardCornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: lineWidth)
            )
            .shadow(color: glow ? borderColor.opacity(0.28) : .clear, radius: glow ? 10 : 0, x: 0, y: 4)
    }
}

extension View {
    func rpgCard(borderColor: Color = RPGTheme.borderSubtle, lineWidth: CGFloat = 1, glow: Bool = false) -> some View {
        modifier(RPGCardModifier(borderColor: borderColor, lineWidth: lineWidth, glow: glow))
    }
}
