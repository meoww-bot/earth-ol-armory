import UIKit
import ArmoryCore

/// 高精度 PBR 布料实时着色与分层合成引擎
/// 将中性银灰 3D 透明 PNG（角色服装层 / 透明底单品槽位图）按任意官方 Hex 颜色实时染色，
/// 完整保留 3D 布料褶皱、拉链阴影与暗色高光轮廓，并做内存缓存确保 60fps 零卡顿。
enum PBRImageTintEngine {
    private static let rawCache = NSCache<NSString, UIImage>()
    private static let tintedCache = NSCache<NSString, UIImage>()
    private static let composedAvatarCache = NSCache<NSString, UIImage>()

    // MARK: - 原始资源读取

    static func loadRaw(named name: String, subdirectory: String) -> UIImage? {
        let key = "\(subdirectory)/\(name)" as NSString
        if let cached = rawCache.object(forKey: key) {
            return cached
        }
        let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: subdirectory)
            ?? Bundle.main.url(forResource: name, withExtension: "png")
        guard let url, let image = UIImage(contentsOfFile: url.path) else {
            return nil
        }
        rawCache.setObject(image, forKey: key)
        return image
    }

    // MARK: - 透明底 3D 槽位单品图标

    /// 智能识别外套版型，避免把 Solano Down / Andessa / 水泽 / Atom 等光滑外层防风羽绒或棉服误渲染成排骨羽绒服
    private static func upperShellArchetype(for item: GearItem) -> String {
        let text = "\(item.name) \(item.brand) \(item.fabricDetail) \(item.notes)".lowercased()

        // 1. 明确属于外露横排骨/绗缝格纹的羽绒服
        let baffledPufferKeywords = [
            "cerium", "thorium", "down sweater", "nuptse", "1996", "nano puff",
            "superior down", "排骨", "轻型羽绒", "便携羽绒", "羽绒内胆", "绗缝", "面包服", "puffer"
        ]
        if baffledPufferKeywords.contains(where: { text.contains($0) }) {
            return "puffer"
        }

        // 2. 明确属于光滑外层（无外露排骨压线）的防风/防水羽绒或棉服
        let smoothDownKeywords = [
            "solano", "andessa", "mizusawa", "水泽", "therme", "macai", "ralle", "piedmont",
            "camosun", "fission", "atom", "proton", "windstopper", "infinium", "gore-tex",
            "派克", "parka", "防水羽绒", "防风羽绒", "无缝羽绒", "光滑", "棉服", "化纤棉"
        ]
        let isInsulated = item.material == .down
            || item.material == .syntheticInsulation
            || text.contains("down")
            || text.contains("羽绒")
            || text.contains("atom")
            || text.contains("棉服")
        if isInsulated && smoothDownKeywords.contains(where: { text.contains($0) }) {
            return "smooth_down"
        }

        // 3. 通用羽绒兜底：带较高防水指标（>=65，典型城市防风/防水派克羽绒）用光滑版；其余普通羽绒用排骨版
        if item.material == .down {
            return item.stats.waterproof >= 65 ? "smooth_down" : "puffer"
        }
        if item.material == .syntheticInsulation {
            return "smooth_down"
        }
        return "hardshell"
    }

    private static func isCapHeadgear(_ item: GearItem) -> Bool {
        let lower = item.name.lowercased()
        return lower.contains("cap")
            || item.name.contains("鸭舌")
            || item.name.contains("防晒")
            || item.name.contains("棒球")
    }

    /// 根据装备的槽位、材质与名称自动匹配对应的透明底 3D 单品模型图标名
    static func slotIconName(for item: GearItem) -> String {
        let lower = item.name.lowercased()
        switch item.slot {
        case .head:
            return isCapHeadgear(item) ? "icon_cap" : "icon_beanie"
        case .shell:
            if item.material == .woolCashmere || lower.contains("overcoat") || lower.contains("trench") || item.name.contains("大衣") || item.name.contains("呢") {
                return "icon_overcoat"
            }
            switch upperShellArchetype(for: item) {
            case "smooth_down": return "icon_smooth_down"
            case "puffer": return "icon_puffer"
            default: return "icon_hardshell"
            }
        case .mid:
            let arch = upperShellArchetype(for: item)
            if arch == "smooth_down" { return "icon_smooth_down" }
            if arch == "puffer" { return "icon_puffer" }
            return "icon_midlayer"
        case .base:
            if lower.contains("shirt") || lower.contains("oxford") || item.name.contains("衬衫") {
                return "icon_shirt"
            }
            return "icon_baselayer"
        case .bottom:
            if lower.contains("short") || lower.contains("baggies") || item.name.contains("短裤") {
                return "icon_shorts"
            }
            return "icon_pants"
        case .footwear:
            return "icon_sneakers"
        case .bag:
            if lower.contains("sling") || lower.contains("crossbody") || item.name.contains("斜挎") || item.name.contains("腰包") || item.name.contains("单肩") {
                return "icon_sling"
            }
            return "icon_backpack"
        case .accessory:
            if lower.contains("scarf") || item.name.contains("围巾") {
                return "icon_scarf"
            }
            return "icon_sunglasses"
        }
    }

    /// 返回按装备主色调 PBR 实时着色的纯透明底 3D 槽位图标
    static func tintedSlotIcon(for item: GearItem) -> UIImage? {
        let iconName = slotIconName(for: item)
        let hex = GearColor.normalizedHex(item.primaryColor.hex)
        return tintedImage(named: iconName, subdirectory: "RPGGearIcons", hexColor: hex, contrast: 1.15)
    }

    // MARK: - 3D 拟人角色整套服装合成

    /// 将 3D 拟人素体 + 所有当前穿戴装备对应的透明 3D 服装层（实时染色后）合成为一张高清晰透明角色图
    static func composeAvatar(
        gender: CharacterGender,
        equippedBySlot: [GearSlot: GearItem]
    ) -> UIImage? {
        let prefix = gender == .female ? "female" : "male"
        let sig = equippedBySlot
            .sorted { $0.key.sortOrder < $1.key.sortOrder }
            .map { "\($0.key.rawValue):\($0.value.material.rawValue):\($0.value.name.prefix(16)):\($0.value.fabricDetail.prefix(12)):\(GearColor.normalizedHex($0.value.primaryColor.hex))" }
            .joined(separator: "|")
        let cacheKey = "\(prefix)|\(sig)" as NSString
        if let cached = composedAvatarCache.object(forKey: cacheKey) {
            return cached
        }

        guard let base = loadRaw(named: "\(prefix)_base", subdirectory: "RPGAvatar") else {
            return nil
        }

        let size = base.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false

        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let composed = renderer.image { _ in
            let rect = CGRect(origin: .zero, size: size)
            base.draw(in: rect)

            // 1. 下装（长裤 或 短裤+自然小腿）
            if let bottom = equippedBySlot[.bottom] {
                let lower = bottom.name.lowercased()
                let isShorts = lower.contains("short") || lower.contains("baggies") || bottom.name.contains("短裤")
                let hex = GearColor.normalizedHex(bottom.primaryColor.hex)
                if isShorts {
                    if let legs = loadRaw(named: "\(prefix)_bare_legs", subdirectory: "RPGAvatar") {
                        legs.draw(in: rect)
                    }
                    if let shorts = tintedImage(named: "\(prefix)_bottom_shorts", subdirectory: "RPGAvatar", hexColor: hex, contrast: 1.10) {
                        shorts.draw(in: rect)
                    }
                } else if let pants = tintedImage(named: "\(prefix)_bottom_pants", subdirectory: "RPGAvatar", hexColor: hex, contrast: 1.10) {
                    pants.draw(in: rect)
                }
            }

            // 2. 鞋履
            if let footwear = equippedBySlot[.footwear] {
                let hex = GearColor.normalizedHex(footwear.primaryColor.hex)
                if let shoes = tintedImage(named: "\(prefix)_footwear_sneakers", subdirectory: "RPGAvatar", hexColor: hex, contrast: 1.14) {
                    shoes.draw(in: rect)
                }
            }

            // 3. 上身服装层（优先外壳；无外壳显示中层；仅贴身层时实时染色 T 恤）
            if let shell = equippedBySlot[.shell] {
                let arch = upperShellArchetype(for: shell)
                let layerName: String
                switch arch {
                case "smooth_down": layerName = "\(prefix)_shell_smooth_down"
                case "puffer": layerName = "\(prefix)_shell_puffer"
                default: layerName = "\(prefix)_shell_hardshell"
                }
                let hex = GearColor.normalizedHex(shell.primaryColor.hex)
                if let layer = tintedImage(named: layerName, subdirectory: "RPGAvatar", hexColor: hex, contrast: 1.12) {
                    layer.draw(in: rect)
                }
            } else if let mid = equippedBySlot[.mid] {
                let arch = upperShellArchetype(for: mid)
                let layerName: String
                switch arch {
                case "smooth_down": layerName = "\(prefix)_shell_smooth_down"
                case "puffer": layerName = "\(prefix)_shell_puffer"
                default: layerName = "\(prefix)_mid_fleece"
                }
                let hex = GearColor.normalizedHex(mid.primaryColor.hex)
                if let layer = tintedImage(named: layerName, subdirectory: "RPGAvatar", hexColor: hex, contrast: 1.10) {
                    layer.draw(in: rect)
                }
            } else if let baseLayer = equippedBySlot[.base] {
                let hex = GearColor.normalizedHex(baseLayer.primaryColor.hex)
                if let tee = tintedImage(named: "\(prefix)_base_tee", subdirectory: "RPGAvatar", hexColor: hex, contrast: 1.08) {
                    tee.draw(in: rect)
                }
            }

            // 4. 背包肩带（叠加在外套肩膀上）
            if let bag = equippedBySlot[.bag] {
                let hex = GearColor.normalizedHex(bag.primaryColor.hex)
                if let pack = tintedImage(named: "\(prefix)_bag_backpack", subdirectory: "RPGAvatar", hexColor: hex, contrast: 1.14) {
                    pack.draw(in: rect)
                }
            }

            // 5. 头部冷帽 / 鸭舌帽
            if let head = equippedBySlot[.head] {
                let hex = GearColor.normalizedHex(head.primaryColor.hex)
                let hatName = isCapHeadgear(head) ? "\(prefix)_head_cap" : "\(prefix)_head_beanie"
                if let hat = tintedImage(named: hatName, subdirectory: "RPGAvatar", hexColor: hex, contrast: 1.10) {
                    hat.draw(in: rect)
                }
            }
        }

        composedAvatarCache.setObject(composed, forKey: cacheKey)
        return composed
    }

    // MARK: - 核心 PBR 像素级着色算法（保留 3D 褶皱明暗与暗色边缘高光）

    static func tintedImage(
        named name: String,
        subdirectory: String,
        hexColor: String,
        contrast: Double = 1.10
    ) -> UIImage? {
        let normalized = GearColor.normalizedHex(hexColor)
        let key = "\(subdirectory)/\(name)@\(normalized)" as NSString
        if let cached = tintedCache.object(forKey: key) {
            return cached
        }
        guard let source = loadRaw(named: name, subdirectory: subdirectory),
              let cgImage = source.cgImage else {
            return nil
        }

        let width = cgImage.width
        let height = cgImage.height
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        guard let ctx = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return source
        }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        let (tr, tg, tb) = rgbComponents(fromHex: normalized)
        let isDark = (tr + tg + tb) < 160.0
        let specGain: Double = isDark ? 165.0 : 110.0
        let darkLift: Double = isDark ? 14.0 : 0.0

        let count = pixels.count
        var i = 0
        while i < count {
            let alphaByte = pixels[i + 3]
            if alphaByte > 0 {
                let a = Double(alphaByte) / 255.0
                // 解预乘，确保半透明抗锯齿边缘不发灰、不泛白
                let sr = min(255.0, Double(pixels[i]) / a)
                let sg = min(255.0, Double(pixels[i + 1]) / a)
                let sb = min(255.0, Double(pixels[i + 2]) / a)

                let lum = (0.299 * sr + 0.587 * sg + 0.114 * sb) / 255.0
                let rawShade = lum / 0.76
                let shade = max(0.18, min(1.38, 1.0 + (rawShade - 1.0) * contrast))
                let spec = max(0.0, (lum - 0.72) * specGain)

                let nr = max(0.0, min(255.0, tr * shade + spec * 0.50 + darkLift * lum))
                let ng = max(0.0, min(255.0, tg * shade + spec * 0.54 + darkLift * lum))
                let nb = max(0.0, min(255.0, tb * shade + spec * 0.62 + darkLift * lum))

                // 重新预乘写回
                pixels[i]     = UInt8(max(0, min(255, Int((nr * a).rounded()))))
                pixels[i + 1] = UInt8(max(0, min(255, Int((ng * a).rounded()))))
                pixels[i + 2] = UInt8(max(0, min(255, Int((nb * a).rounded()))))
            }
            i += 4
        }

        guard let outCG = ctx.makeImage() else { return source }
        let result = UIImage(cgImage: outCG, scale: source.scale, orientation: source.imageOrientation)
        tintedCache.setObject(result, forKey: key)
        return result
    }

    private static func rgbComponents(fromHex hex: String) -> (Double, Double, Double) {
        let cleaned = String(hex.dropFirst())
        let value = UInt32(cleaned, radix: 16) ?? 0x2B2E34
        let r = Double((value >> 16) & 0xFF)
        let g = Double((value >> 8) & 0xFF)
        let b = Double(value & 0xFF)
        return (r, g, b)
    }
}
