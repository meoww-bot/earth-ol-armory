import SwiftUI
import ArmoryCore

/// 专用于 RPG 角色装备槽的纯透明底 3D 单品浮空图标（无人物、无底色块，自动按装备实际颜色实时上色）
struct TransparentSlotIconView: View {
    let item: GearItem
    var size: CGFloat = 54

    var body: some View {
        ZStack {
            // 柔和冷白轮廓背光，确保纯黑装备也能在深色玻璃槽位中清晰呈现立体结构
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#94AFD2").opacity(0.20), Color.clear],
                        center: .center,
                        startRadius: 2,
                        endRadius: size * 0.58
                    )
                )
                .frame(width: size * 1.05, height: size * 1.05)

            if let iconImage = PBRImageTintEngine.tintedSlotIcon(for: item) {
                Image(uiImage: iconImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .shadow(color: .black.opacity(0.45), radius: 5, y: 3)
            } else {
                Image(systemName: item.slot.sfSymbol)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(item.primaryColor.swiftUIColor)
            }
        }
    }
}
