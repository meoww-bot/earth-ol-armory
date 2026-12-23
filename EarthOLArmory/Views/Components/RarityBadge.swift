import SwiftUI
import ArmoryCore

struct RarityBadge: View {
    let rarity: GearRarity
    var showEnglish: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(rarity.color)
                .frame(width: 6, height: 6)
            Text(showEnglish ? "\(rarity.displayName) · \(rarity.englishName)" : rarity.displayName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(rarity.color)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(rarity.color.opacity(0.14))
        .overlay(
            Capsule().strokeBorder(rarity.color.opacity(0.45), lineWidth: 0.8)
        )
        .clipShape(Capsule())
    }
}
