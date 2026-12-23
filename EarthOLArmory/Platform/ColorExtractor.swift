import UIKit
import ArmoryCore

/// 从衣物照片中心区域采样主色调（自动过滤纯背景边缘与透明像素）
enum ColorExtractor {
    static func extractDominantColor(from image: UIImage) -> GearColor? {
        guard let cgImage = image.cgImage else { return nil }

        let sampleSize = 32
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * sampleSize
        var buffer = [UInt8](repeating: 0, count: sampleSize * bytesPerRow)

        guard let context = CGContext(
            data: &buffer,
            width: sampleSize,
            height: sampleSize,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: sampleSize, height: sampleSize))

        // 采样中心 60% 区域，权重向画面中心倾斜以避开桌面/白墙背景
        var sumR = 0.0
        var sumG = 0.0
        var sumB = 0.0
        var totalWeight = 0.0

        let start = sampleSize / 5
        let end = sampleSize - start
        let mid = Double(sampleSize) / 2.0

        for y in start..<end {
            for x in start..<end {
                let offset = y * bytesPerRow + x * bytesPerPixel
                let r = Double(buffer[offset])
                let g = Double(buffer[offset + 1])
                let b = Double(buffer[offset + 2])
                let a = Double(buffer[offset + 3])
                guard a > 128 else { continue }

                let dx = (Double(x) - mid) / mid
                let dy = (Double(y) - mid) / mid
                let weight = max(0.2, 1.0 - sqrt(dx * dx + dy * dy))

                sumR += r * weight
                sumG += g * weight
                sumB += b * weight
                totalWeight += weight
            }
        }

        guard totalWeight > 0 else { return nil }
        let avgR = Int((sumR / totalWeight).rounded())
        let avgG = Int((sumG / totalWeight).rounded())
        let avgB = Int((sumB / totalWeight).rounded())
        let hex = String(format: "#%02X%02X%02X", avgR, avgG, avgB)
        return GearColor.closestNamed(toHex: hex)
    }
}
