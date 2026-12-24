import SwiftUI
import SceneKit
import UIKit
import ArmoryCore

/// 原生 SceneKit 3D 拟人角色舞台（支持身高/体重/体型实时形变、360° 手势旋转、多层真实装备着装渲染与全息底座）
struct SceneKitCharacterView: UIViewRepresentable {
    let profile: CharacterProfile
    let equippedBySlot: [GearSlot: GearItem]
    var initialYawDegrees: Float = 14
    var allowsHorizontalRotation: Bool = true

    func makeCoordinator() -> Coordinator {
        Coordinator(initialYaw: initialYawDegrees * .pi / 180)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.rendersContinuously = false

        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        setupCameraAndLighting(in: scene)

        let turntable = buildPedestal()
        turntable.name = "turntable"
        scene.rootNode.addChildNode(turntable)

        let avatarRoot = SCNNode()
        avatarRoot.name = "avatarRoot"
        avatarRoot.eulerAngles.y = context.coordinator.currentYaw
        scene.rootNode.addChildNode(avatarRoot)

        // 轻微呼吸待机动画
        let breathUp = SCNAction.moveBy(x: 0, y: 0.015, z: 0, duration: 1.8)
        breathUp.timingMode = .easeInEaseOut
        let breathDown = SCNAction.moveBy(x: 0, y: -0.015, z: 0, duration: 1.8)
        breathDown.timingMode = .easeInEaseOut
        avatarRoot.runAction(.repeatForever(.sequence([breathUp, breathDown])))

        view.scene = scene

        if allowsHorizontalRotation {
            let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
            view.addGestureRecognizer(pan)
            context.coordinator.avatarNode = avatarRoot
        }

        rebuildAvatar(in: avatarRoot)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        guard let avatarRoot = uiView.scene?.rootNode.childNode(withName: "avatarRoot", recursively: false) else { return }
        context.coordinator.avatarNode = avatarRoot
        rebuildAvatar(in: avatarRoot)
    }

    // MARK: - 3D 灯光与相机

    private func setupCameraAndLighting(in scene: SCNScene) {
        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 34
        cameraNode.camera?.zNear = 0.1
        cameraNode.camera?.zFar = 50
        cameraNode.position = SCNVector3(0, 0.98, 3.65)
        cameraNode.look(at: SCNVector3(0, 0.88, 0))
        scene.rootNode.addChildNode(cameraNode)

        // 柔和主光
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .omni
        keyLight.light?.intensity = 1050
        keyLight.light?.color = UIColor(red: 0.96, green: 0.97, blue: 1.0, alpha: 1.0)
        keyLight.position = SCNVector3(1.8, 2.6, 2.8)
        scene.rootNode.addChildNode(keyLight)

        // 冷冰蓝轮廓背光（左）
        let cyanRim = SCNNode()
        cyanRim.light = SCNLight()
        cyanRim.light?.type = .omni
        cyanRim.light?.intensity = 780
        cyanRim.light?.color = UIColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 1.0)
        cyanRim.position = SCNVector3(-2.2, 1.8, -1.6)
        scene.rootNode.addChildNode(cyanRim)

        // 琥珀金轮廓背光（右）
        let goldRim = SCNNode()
        goldRim.light = SCNLight()
        goldRim.light?.type = .omni
        goldRim.light?.intensity = 620
        goldRim.light?.color = UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1.0)
        goldRim.position = SCNVector3(2.2, 1.3, -1.5)
        scene.rootNode.addChildNode(goldRim)

        // 柔和环境补光
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 340
        ambient.light?.color = UIColor(red: 0.55, green: 0.64, blue: 0.78, alpha: 1.0)
        scene.rootNode.addChildNode(ambient)
    }

    // MARK: - 全息旋转底座

    private func buildPedestal() -> SCNNode {
        let node = SCNNode()

        // 深色底盘
        let disc = SCNCylinder(radius: 0.62, height: 0.03)
        disc.radialSegmentCount = 48
        let discMat = SCNMaterial()
        discMat.lightingModel = .physicallyBased
        discMat.diffuse.contents = UIColor(red: 0.07, green: 0.10, blue: 0.16, alpha: 0.92)
        discMat.metalness.contents = 0.6
        discMat.roughness.contents = 0.35
        disc.materials = [discMat]
        let discNode = SCNNode(geometry: disc)
        discNode.position = SCNVector3(0, -0.02, 0)
        node.addChildNode(discNode)

        // 外圈青色发光全息环
        let outerRing = SCNTorus(ringRadius: 0.62, pipeRadius: 0.011)
        outerRing.ringSegmentCount = 64
        let cyanGlow = SCNMaterial()
        cyanGlow.diffuse.contents = UIColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 1.0)
        cyanGlow.emission.contents = UIColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.95)
        outerRing.materials = [cyanGlow]
        let outerNode = SCNNode(geometry: outerRing)
        outerNode.position = SCNVector3(0, 0.0, 0)
        node.addChildNode(outerNode)

        // 内圈琥珀金发光环
        let innerRing = SCNTorus(ringRadius: 0.44, pipeRadius: 0.008)
        innerRing.ringSegmentCount = 48
        let goldGlow = SCNMaterial()
        goldGlow.diffuse.contents = UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1.0)
        goldGlow.emission.contents = UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 0.9)
        innerRing.materials = [goldGlow]
        let innerNode = SCNNode(geometry: innerRing)
        innerNode.position = SCNVector3(0, 0.005, 0)
        node.addChildNode(innerNode)

        // 缓慢旋转的外围刻度虚环
        let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 22)
        outerNode.runAction(.repeatForever(spin))

        return node
    }

    // MARK: - 参数化 3D 拟人角色 + 装备模型装配

    private func rebuildAvatar(in root: SCNNode) {
        root.childNodes.forEach { $0.removeFromParentNode() }

        let hScale = profile.heightScale
        let wScale = profile.torsoWidthScale
        let shScale = profile.shoulderScale
        let hipScale = profile.hipScale

        let body = SCNNode()
        body.scale = SCNVector3(1, hScale, 1)
        root.addChildNode(body)

        // 装备状态提取
        let headGear = equippedBySlot[.head]
        let shell = equippedBySlot[.shell]
        let mid = equippedBySlot[.mid]
        let base = equippedBySlot[.base]
        let bottom = equippedBySlot[.bottom]
        let footwear = equippedBySlot[.footwear]
        let bag = equippedBySlot[.bag]
        let accessory = equippedBySlot[.accessory]

        // 材质准备
        let skinMat = pbrMaterial(uiColor: UIColor(red: 0.90, green: 0.77, blue: 0.66, alpha: 1.0), roughness: 0.52, metalness: 0.02)
        let hairMat = pbrMaterial(uiColor: UIColor(red: 0.10, green: 0.12, blue: 0.16, alpha: 1.0), roughness: 0.58, metalness: 0.08)

        let topItem = shell ?? mid ?? base
        let topMat = gearMaterial(for: topItem, fallbackHex: "#243040")
        let innerMat = gearMaterial(for: (shell != nil ? (mid ?? base) : base), fallbackHex: "#475569")
        let bottomMat = gearMaterial(for: bottom, fallbackHex: "#2B323D")
        let shoeMat = gearMaterial(for: footwear, fallbackHex: "#1E242E")
        let soleMat = pbrMaterial(uiColor: UIColor(red: 0.80, green: 0.84, blue: 0.89, alpha: 1.0), roughness: 0.65, metalness: 0.05)

        let isPuffer = shell?.material == .down
        let isShorts = bottom.map { $0.name.lowercased().contains("short") || $0.name.contains("短裤") } ?? false
        let isShortSleeve = shell == nil && mid == nil && (base.map {
            let n = $0.name.lowercased()
            return n.contains("tee") || n.contains("短袖") || n.contains("t恤") || n.contains("t 恤") || n.contains("五分袖")
        } ?? false)

        // 1. 头部与发型
        let headGroup = SCNNode()
        headGroup.position = SCNVector3(0, 1.56, 0)
        body.addChildNode(headGroup)

        let neck = SCNCylinder(radius: 0.048 * CGFloat(wScale), height: 0.10)
        neck.materials = [skinMat]
        let neckNode = SCNNode(geometry: neck)
        neckNode.position = SCNVector3(0, -0.09, 0)
        headGroup.addChildNode(neckNode)

        let headGeo = SCNSphere(radius: profile.gender == .female ? 0.105 : 0.112)
        headGeo.segmentCount = 36
        headGeo.materials = [skinMat]
        let headNode = SCNNode(geometry: headGeo)
        headNode.scale = SCNVector3(0.92, 1.08, 0.96)
        headGroup.addChildNode(headNode)

        // 精致立体发型
        let hairCap = SCNSphere(radius: profile.gender == .female ? 0.111 : 0.118)
        hairCap.segmentCount = 32
        hairCap.materials = [hairMat]
        let hairNode = SCNNode(geometry: hairCap)
        hairNode.position = SCNVector3(0, 0.024, -0.015)
        hairNode.scale = SCNVector3(0.95, 0.92, 0.98)
        headGroup.addChildNode(hairNode)

        if profile.gender == .female {
            let backHair = SCNCapsule(capRadius: 0.085, height: 0.24)
            backHair.materials = [hairMat]
            let backNode = SCNNode(geometry: backHair)
            backNode.position = SCNVector3(0, -0.06, -0.065)
            headGroup.addChildNode(backNode)
        }

        // 双眼
        let eyeMat = pbrMaterial(uiColor: UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1.0), roughness: 0.15, metalness: 0.2)
        for side: Float in [-1, 1] {
            let eye = SCNSphere(radius: 0.011)
            eye.materials = [eyeMat]
            let eyeNode = SCNNode(geometry: eye)
            eyeNode.position = SCNVector3(side * 0.036, 0.008, 0.096)
            headGroup.addChildNode(eyeNode)
        }

        // 头部装备（冷帽/鸭舌帽）
        if let headGear {
            let hatMat = gearMaterial(for: headGear, fallbackHex: headGear.primaryColor.hex)
            let isCap = headGear.name.lowercased().contains("cap") || headGear.name.contains("鸭舌") || headGear.name.contains("防晒")
            let crown = SCNSphere(radius: 0.123)
            crown.materials = [hatMat]
            let crownNode = SCNNode(geometry: crown)
            crownNode.position = SCNVector3(0, 0.045, -0.005)
            crownNode.scale = SCNVector3(0.96, 0.78, 0.98)
            headGroup.addChildNode(crownNode)

            let cuff = SCNTorus(ringRadius: 0.108, pipeRadius: 0.022)
            cuff.materials = [hatMat]
            let cuffNode = SCNNode(geometry: cuff)
            cuffNode.position = SCNVector3(0, 0.042, 0)
            headGroup.addChildNode(cuffNode)

            if isCap {
                let brim = SCNBox(width: 0.16, height: 0.014, length: 0.13, chamferRadius: 0.006)
                brim.materials = [hatMat]
                let brimNode = SCNNode(geometry: brim)
                brimNode.position = SCNVector3(0, 0.036, 0.11)
                brimNode.eulerAngles.x = 0.12
                headGroup.addChildNode(brimNode)
            }
        }

        // 墨镜配件
        if let acc = accessory, acc.name.contains("墨镜") || acc.name.lowercased().contains("wayfarer") || acc.name.lowercased().contains("sunglass") {
            let glassMat = pbrMaterial(uiColor: uiColor(fromHex: acc.primaryColor.hex), roughness: 0.08, metalness: 0.75)
            for side: Float in [-1, 1] {
                let lens = SCNBox(width: 0.046, height: 0.028, length: 0.012, chamferRadius: 0.005)
                lens.materials = [glassMat]
                let lensNode = SCNNode(geometry: lens)
                lensNode.position = SCNVector3(side * 0.036, 0.01, 0.106)
                headGroup.addChildNode(lensNode)
            }
            let bridge = SCNBox(width: 0.028, height: 0.006, length: 0.01, chamferRadius: 0.002)
            bridge.materials = [glassMat]
            let bridgeNode = SCNNode(geometry: bridge)
            bridgeNode.position = SCNVector3(0, 0.014, 0.106)
            headGroup.addChildNode(bridgeNode)
        }

        // 2. 上身躯干（根据是否穿外壳/羽绒动态增加层次与厚度）
        let chestBulk: Float = isPuffer ? 1.14 : (shell != nil ? 1.06 : 1.0)
        let torsoWidth = 0.34 * shScale * chestBulk
        let torsoDepth = 0.18 * wScale * chestBulk
        let torsoHeight: Float = 0.50

        let torso = SCNBox(
            width: CGFloat(torsoWidth),
            height: CGFloat(torsoHeight),
            length: CGFloat(torsoDepth),
            chamferRadius: CGFloat(isPuffer ? 0.085 : 0.068)
        )
        torso.materials = [topMat]
        let torsoNode = SCNNode(geometry: torso)
        torsoNode.position = SCNVector3(0, 1.16, 0)
        body.addChildNode(torsoNode)

        // 羽绒服横格纹立体压线
        if isPuffer {
            for idx in 0..<4 {
                let baffle = SCNTorus(ringRadius: CGFloat(torsoWidth * 0.45), pipeRadius: 0.016)
                baffle.materials = [topMat]
                let bNode = SCNNode(geometry: baffle)
                bNode.position = SCNVector3(0, 0.99 + Float(idx) * 0.11, 0)
                bNode.scale = SCNVector3(1.0, 0.7, torsoDepth / torsoWidth)
                body.addChildNode(bNode)
            }
        }

        // 外壳高领 / 风帽 / 压胶拉链与领口内搭层次
        if shell != nil || mid != nil {
            let collar = SCNCylinder(radius: 0.085 * CGFloat(wScale), height: 0.095)
            collar.materials = [topMat]
            let collarNode = SCNNode(geometry: collar)
            collarNode.position = SCNVector3(0, 1.425, -0.008)
            body.addChildNode(collarNode)

            // 领口露出的中层/贴身层 V 型色块
            let innerV = SCNBox(width: 0.085, height: 0.11, length: 0.03, chamferRadius: 0.01)
            innerV.materials = [innerMat]
            let innerNode = SCNNode(geometry: innerV)
            innerNode.position = SCNVector3(0, 1.385, torsoDepth * 0.46)
            body.addChildNode(innerNode)

            // 压胶中轴拉链线
            let zipMat = pbrMaterial(uiColor: UIColor(white: 0.16, alpha: 0.95), roughness: 0.35, metalness: 0.4)
            let zip = SCNBox(width: 0.010, height: CGFloat(torsoHeight * 0.94), length: 0.012, chamferRadius: 0.003)
            zip.materials = [zipMat]
            let zipNode = SCNNode(geometry: zip)
            zipNode.position = SCNVector3(0, 1.16, torsoDepth * 0.50)
            body.addChildNode(zipNode)
        }

        // 外壳背后折叠风帽
        if let shell, shell.name.lowercased().contains("hood") || shell.name.contains("连帽") || shell.name.contains("Beta") || shell.name.contains("Alpha") || shell.name.contains("Solano") {
            let hood = SCNSphere(radius: 0.105)
            hood.materials = [topMat]
            let hoodNode = SCNNode(geometry: hood)
            hoodNode.position = SCNVector3(0, 1.41, -0.095)
            hoodNode.scale = SCNVector3(1.1, 0.75, 0.85)
            body.addChildNode(hoodNode)
        }

        // 围巾配件
        if let acc = accessory, acc.name.contains("围巾") || acc.name.lowercased().contains("scarf") {
            let scarfMat = gearMaterial(for: acc, fallbackHex: acc.primaryColor.hex)
            let wrap = SCNTorus(ringRadius: 0.095, pipeRadius: 0.036)
            wrap.materials = [scarfMat]
            let wrapNode = SCNNode(geometry: wrap)
            wrapNode.position = SCNVector3(0, 1.43, 0.01)
            body.addChildNode(wrapNode)

            let tail = SCNBox(width: 0.07, height: 0.24, length: 0.026, chamferRadius: 0.01)
            tail.materials = [scarfMat]
            let tailNode = SCNNode(geometry: tail)
            tailNode.position = SCNVector3(0.055, 1.29, torsoDepth * 0.52)
            body.addChildNode(tailNode)
        }

        // 3. 双臂与双手
        let armX = torsoWidth * 0.5 + 0.055 * wScale
        let armRadius = 0.052 * wScale * (isPuffer ? 1.12 : 1.0)
        for side: Float in [-1, 1] {
            let upperArm = SCNCapsule(capRadius: CGFloat(armRadius), height: 0.30)
            upperArm.materials = [topMat]
            let upperNode = SCNNode(geometry: upperArm)
            upperNode.position = SCNVector3(side * armX, 1.24, 0)
            upperNode.eulerAngles.z = side * 0.08
            body.addChildNode(upperNode)

            let lowerArm = SCNCapsule(capRadius: CGFloat(armRadius * 0.88), height: 0.28)
            lowerArm.materials = [isShortSleeve ? skinMat : topMat]
            let lowerNode = SCNNode(geometry: lowerArm)
            lowerNode.position = SCNVector3(side * (armX + 0.02), 1.00, 0.015)
            lowerNode.eulerAngles.z = side * 0.04
            body.addChildNode(lowerNode)

            let hand = SCNSphere(radius: 0.042 * CGFloat(wScale))
            hand.materials = [skinMat]
            let handNode = SCNNode(geometry: hand)
            handNode.position = SCNVector3(side * (armX + 0.025), 0.84, 0.02)
            body.addChildNode(handNode)
        }

        // 4. 胯部与双腿（长裤 / 短裤）
        let pelvis = SCNBox(width: CGFloat(0.31 * hipScale), height: 0.16, length: CGFloat(0.175 * wScale), chamferRadius: 0.06)
        pelvis.materials = [bottomMat]
        let pelvisNode = SCNNode(geometry: pelvis)
        pelvisNode.position = SCNVector3(0, 0.86, 0)
        body.addChildNode(pelvisNode)

        let legSpacing: Float = 0.088 * hipScale
        let thighR = 0.070 * hipScale
        let calfR = 0.056 * wScale

        for side: Float in [-1, 1] {
            let thigh = SCNCapsule(capRadius: CGFloat(thighR), height: 0.42)
            thigh.materials = [bottomMat]
            let thighNode = SCNNode(geometry: thigh)
            thighNode.position = SCNVector3(side * legSpacing, 0.64, 0)
            body.addChildNode(thighNode)

            let calf = SCNCapsule(capRadius: CGFloat(calfR), height: 0.42)
            calf.materials = [isShorts ? skinMat : bottomMat]
            let calfNode = SCNNode(geometry: calf)
            calfNode.position = SCNVector3(side * (legSpacing + 0.008), 0.28, 0)
            body.addChildNode(calfNode)

            // 5. 鞋履（鞋面 + 缓震中底）
            let shoeUpper = SCNBox(width: 0.105, height: 0.085, length: 0.23, chamferRadius: 0.036)
            shoeUpper.materials = [shoeMat]
            let shoeNode = SCNNode(geometry: shoeUpper)
            shoeNode.position = SCNVector3(side * (legSpacing + 0.012), 0.068, 0.048)
            shoeNode.eulerAngles.y = side * 0.08
            body.addChildNode(shoeNode)

            let midsole = SCNBox(width: 0.112, height: 0.032, length: 0.242, chamferRadius: 0.014)
            midsole.materials = [soleMat]
            let soleNode = SCNNode(geometry: midsole)
            soleNode.position = SCNVector3(side * (legSpacing + 0.012), 0.024, 0.050)
            soleNode.eulerAngles.y = side * 0.08
            body.addChildNode(soleNode)
        }

        // 6. 背包 + 肩带
        if let bag {
            let bagMat = gearMaterial(for: bag, fallbackHex: bag.primaryColor.hex)
            let pack = SCNBox(width: 0.27, height: 0.42, length: 0.15, chamferRadius: 0.05)
            pack.materials = [bagMat]
            let packNode = SCNNode(geometry: pack)
            packNode.position = SCNVector3(0, 1.18, -(torsoDepth * 0.5 + 0.075))
            body.addChildNode(packNode)

            for side: Float in [-1, 1] {
                let strap = SCNBox(width: 0.036, height: 0.36, length: 0.018, chamferRadius: 0.008)
                strap.materials = [bagMat]
                let strapNode = SCNNode(geometry: strap)
                strapNode.position = SCNVector3(side * torsoWidth * 0.33, 1.24, torsoDepth * 0.50 + 0.006)
                body.addChildNode(strapNode)
            }
        }
    }

    private func gearMaterial(for item: GearItem?, fallbackHex: String) -> SCNMaterial {
        let hex = item?.primaryColor.hex ?? fallbackHex
        let color = uiColor(fromHex: hex)
        let roughness: CGFloat
        let metalness: CGFloat
        switch item?.material {
        case .goreTex, .syntheticShell:
            roughness = 0.46; metalness = 0.08
        case .down, .syntheticInsulation:
            roughness = 0.38; metalness = 0.12
        case .fleece, .merinoWool, .woolCashmere, .cotton:
            roughness = 0.84; metalness = 0.0
        case .leather:
            roughness = 0.32; metalness = 0.15
        default:
            roughness = 0.65; metalness = 0.04
        }
        return pbrMaterial(uiColor: color, roughness: roughness, metalness: metalness)
    }

    private func pbrMaterial(uiColor: UIColor, roughness: CGFloat, metalness: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = uiColor
        m.roughness.contents = roughness
        m.metalness.contents = metalness
        return m
    }

    private func uiColor(fromHex hex: String) -> UIColor {
        let normalized = GearColor.normalizedHex(hex)
        let cleaned = String(normalized.dropFirst())
        let value = UInt32(cleaned, radix: 16) ?? 0x2B2E34
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1.0)
    }

    // MARK: - 360° 水平拖动旋转

    final class Coordinator: NSObject {
        weak var avatarNode: SCNNode?
        var currentYaw: Float

        init(initialYaw: Float) {
            self.currentYaw = initialYaw
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view)
            let deltaYaw = Float(translation.x) * 0.012
            if gesture.state == .changed {
                avatarNode?.eulerAngles.y = currentYaw + deltaYaw
            } else if gesture.state == .ended || gesture.state == .cancelled {
                currentYaw += deltaYaw
            }
        }
    }
}
