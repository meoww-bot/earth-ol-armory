import Foundation

public enum CharacterGender: String, Codable, CaseIterable, Identifiable, Sendable {
    case male
    case female

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .male: return "男"
        case .female: return "女"
        }
    }
}

public enum BodyBuild: String, Codable, CaseIterable, Identifiable, Sendable {
    case slim
    case athletic
    case broad

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .slim: return "偏瘦"
        case .athletic: return "标准运动"
        case .broad: return "健硕"
        }
    }

    public var widthFactor: Double {
        switch self {
        case .slim: return 0.90
        case .athletic: return 1.00
        case .broad: return 1.12
        }
    }
}

/// 玩家 3D 角色体型参数（用于驱动 SceneKit 3D 人偶形变与 AI 虚拟试穿）
public struct CharacterProfile: Codable, Equatable, Sendable {
    public var gender: CharacterGender
    public var heightCm: Int
    public var weightKg: Int
    public var build: BodyBuild

    public init(
        gender: CharacterGender = .male,
        heightCm: Int = 175,
        weightKg: Int = 68,
        build: BodyBuild = .athletic
    ) {
        self.gender = gender
        self.heightCm = min(210, max(140, heightCm))
        self.weightKg = min(140, max(35, weightKg))
        self.build = build
    }

    public var bmi: Double {
        let h = Double(heightCm) / 100.0
        guard h > 0 else { return 22.0 }
        return Double(weightKg) / (h * h)
    }

    /// 3D 身高缩放因子（以 175cm 为 1.0 基准）
    public var heightScale: Float {
        Float(min(1.18, max(0.84, Double(heightCm) / 175.0)))
    }

    /// 3D 躯干/四肢围度缩放因子（综合 BMI 与体型偏好）
    public var torsoWidthScale: Float {
        let bmiFactor = min(1.24, max(0.82, 1.0 + (bmi - 22.0) * 0.025))
        let genderFactor = gender == .female ? 0.90 : 1.0
        return Float(bmiFactor * build.widthFactor * genderFactor)
    }

    /// 3D 肩宽缩放因子
    public var shoulderScale: Float {
        let base = Double(torsoWidthScale)
        let extra = gender == .male ? 1.06 : 0.92
        return Float(min(1.28, max(0.80, base * extra)))
    }

    /// 3D 臀胯比例因子
    public var hipScale: Float {
        let base = Double(torsoWidthScale)
        let extra = gender == .female ? 1.08 : 0.96
        return Float(min(1.26, max(0.82, base * extra)))
    }

    public var compactSpecText: String {
        "\(heightCm)cm · \(weightKg)kg"
    }

    public var promptDescription: String {
        let g = gender == .male ? "East Asian young adult male" : "East Asian young adult female"
        let b: String
        switch build {
        case .slim: b = "slim lean build"
        case .athletic: b = "toned athletic build"
        case .broad: b = "broad sturdy build"
        }
        return "\(g), height \(heightCm)cm, weight \(weightKg)kg, \(b)"
    }

    public var cacheSignature: String {
        "\(gender.rawValue)-\(heightCm)-\(weightKg)-\(build.rawValue)"
    }
}
