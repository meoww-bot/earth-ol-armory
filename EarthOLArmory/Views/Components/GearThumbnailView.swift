import SwiftUI
import ArmoryCore

/// 装备缩略图：优先读取本地照片 -> 远程官网图 -> 基于主色调的 RPG 图标底板
struct GearThumbnailView: View {
    let item: GearItem
    var size: CGFloat = 64
    var cornerRadius: CGFloat = 12

    var body: some View {
        Group {
            if let uiImage = ImageStorage.load(fileName: item.imageFileName) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else if let bundled = ImageStorage.loadBundled(named: item.bundledImageName ?? item.primaryColor.bundledImageName) {
                Image(uiImage: bundled)
                    .resizable()
                    .scaledToFill()
            } else if let remote = item.remoteImageURL, let url = URL(string: remote) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(item.rarity.color.opacity(0.45), lineWidth: 1.2)
        )
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(
                colors: [item.primaryColor.swiftUIColor.opacity(0.82), item.primaryColor.swiftUIColor.opacity(0.35)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            LinearGradient(
                colors: [.black.opacity(0.12), .black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            Image(systemName: item.slot.sfSymbol)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
        }
    }
}
