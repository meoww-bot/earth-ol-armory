import SwiftUI
import ArmoryCore

/// 真实 3D 拟人角色分层换装舞台（保留头部自然比例的身高/体重形变 + 全息旋转光环底座 + 2.5D 交互微倾）
struct RealisticAvatarStageView: View {
    let profile: CharacterProfile
    let equippedBySlot: [GearSlot: GearItem]
    var stageHeight: CGFloat = 310
    var allowsDragTilt: Bool = true

    @State private var dragYaw: Double = 0
    @State private var breathing = false
    @State private var ringAngle: Double = 0

    /// 头部保持自然比例不拉伸，仅平滑缩放躯干与四肢宽高
    private var bodyWidthFactor: CGFloat {
        let base = Double(profile.torsoWidthScale)
        let normalized = profile.gender == .female ? (base / 0.90) : base
        return CGFloat(min(1.13, max(0.89, normalized)))
    }

    private var bodyHeightFactor: CGFloat {
        let h = Double(profile.heightScale)
        return CGFloat(min(1.08, max(0.91, 1.0 + (h - 1.0) * 0.55)))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // 底部青金全息旋转底座
            holographicPedestal
                .frame(height: 62)
                .offset(y: 4)

            // 拟人 3D 合成角色（头部与躯干分层缩放，避免拉伸脸部）
            if let composed = PBRImageTintEngine.composeAvatar(
                gender: profile.gender,
                equippedBySlot: equippedBySlot
            ) {
                morphedAvatarView(from: composed)
                    .frame(height: stageHeight - 18)
                    .offset(y: breathing ? -3.0 : 0.0)
                    .rotation3DEffect(
                        .degrees(dragYaw),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.52
                    )
                    .shadow(color: Color(hex: "#22D3EE").opacity(0.14), radius: 14, y: 6)
            } else {
                Image(systemName: "figure.stand")
                    .font(.system(size: 86, weight: .ultraLight))
                    .foregroundStyle(RPGTheme.accentCyan.opacity(0.6))
                    .padding(.bottom, 48)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: stageHeight)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    guard allowsDragTilt else { return }
                    let clamped = max(-18.0, min(18.0, Double(value.translation.width) * 0.14))
                    dragYaw = clamped
                }
                .onEnded { _ in
                    guard allowsDragTilt else { return }
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                        dragYaw = 0
                    }
                }
        )
        .onAppear {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                breathing = true
            }
            withAnimation(.linear(duration: 18).repeatForever(autoreverses: false)) {
                ringAngle = 360
            }
        }
    }

    /// 头部(0...0.215)保持1:1自然比例，颈部以下(0.215...1.0)平滑按身高/体重/体型缩放
    @ViewBuilder
    private func morphedAvatarView(from image: UIImage) -> some View {
        let splitRatio: CGFloat = 0.215
        if let cg = image.cgImage,
           abs(bodyWidthFactor - 1.0) > 0.008 || abs(bodyHeightFactor - 1.0) > 0.008 {
            let fullW = cg.width
            let fullH = cg.height
            let splitPx = Int(CGFloat(fullH) * splitRatio)
            let overlapPx = 3
            let headRect = CGRect(x: 0, y: 0, width: fullW, height: min(fullH, splitPx + overlapPx))
            let bodyRect = CGRect(x: 0, y: splitPx, width: fullW, height: max(1, fullH - splitPx))

            if let headCG = cg.cropping(to: headRect),
               let bodyCG = cg.cropping(to: bodyRect) {
                let totalDisplayH = stageHeight - 20
                let headH = totalDisplayH * splitRatio
                let bodyH = totalDisplayH * (1.0 - splitRatio) * bodyHeightFactor
                let baseW = totalDisplayH * (CGFloat(fullW) / CGFloat(fullH))

                VStack(spacing: -1.5) {
                    Image(uiImage: UIImage(cgImage: headCG))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: baseW, height: headH)
                    Image(uiImage: UIImage(cgImage: bodyCG))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: baseW * bodyWidthFactor, height: bodyH)
                }
            } else {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            }
        } else {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
    }

    private var holographicPedestal: some View {
        Canvas { ctx, size in
            let cx = size.width * 0.5
            let cy = size.height * 0.62
            let rx = min(size.width * 0.45, 96.0)
            let ry: CGFloat = 17.0

            // 底部扩散环境光晕
            let glowRect = CGRect(x: cx - rx * 1.28, y: cy - ry * 1.85, width: rx * 2.56, height: ry * 3.7)
            ctx.fill(
                Path(ellipseIn: glowRect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color(hex: "#22D3EE").opacity(0.24),
                        Color(hex: "#F59E0B").opacity(0.08),
                        .clear
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: 4,
                    endRadius: rx * 1.25
                )
            )

            // 外圈旋转刻度点
            let tickCount = 24
            for i in 0..<tickCount {
                let deg = Double(i) * (360.0 / Double(tickCount)) + ringAngle
                let rad = deg * .pi / 180.0
                let x1 = cx + CGFloat(cos(rad)) * rx * 0.94
                let y1 = cy + CGFloat(sin(rad)) * ry * 0.94
                let x2 = cx + CGFloat(cos(rad)) * rx * 1.03
                let y2 = cy + CGFloat(sin(rad)) * ry * 1.03
                var tickPath = Path()
                tickPath.move(to: CGPoint(x: x1, y: y1))
                tickPath.addLine(to: CGPoint(x: x2, y: y2))
                ctx.stroke(tickPath, with: .color(Color(hex: "#38BDF8").opacity(0.55)), lineWidth: 1.0)
            }

            // 外环冰蓝全息环
            let outerRect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)
            ctx.stroke(Path(ellipseIn: outerRect), with: .color(Color(hex: "#22D3EE").opacity(0.82)), lineWidth: 1.6)

            // 中环淡蓝辅环
            let midRect = CGRect(x: cx - rx * 0.84, y: cy - ry * 0.84, width: rx * 1.68, height: ry * 1.68)
            ctx.stroke(Path(ellipseIn: midRect), with: .color(Color(hex: "#38BDF8").opacity(0.28)), lineWidth: 1.0)

            // 内环琥珀金能量环
            let innerRect = CGRect(x: cx - rx * 0.66, y: cy - ry * 0.66, width: rx * 1.32, height: ry * 1.32)
            ctx.stroke(Path(ellipseIn: innerRect), with: .color(Color(hex: "#F59E0B").opacity(0.86)), lineWidth: 1.6)

            // 核心极细环
            let coreRect = CGRect(x: cx - rx * 0.40, y: cy - ry * 0.40, width: rx * 0.80, height: ry * 0.80)
            ctx.stroke(Path(ellipseIn: coreRect), with: .color(Color(hex: "#22D3EE").opacity(0.42)), lineWidth: 1.0)
        }
        .allowsHitTesting(false)
    }
}
