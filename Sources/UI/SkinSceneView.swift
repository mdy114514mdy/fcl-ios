//
//  SkinSceneView.swift
//  逐项转译 FCL 的 SkinViewer + SkinRenderer：
//  模型/UV/相机/光照/动画/拖拽旋转/回正/双指缩放/点击压扁/体素化第二层。
//

import SceneKit
import SwiftUI
import UIKit

// MARK: - UV

struct BoxUV {
    let u: CGFloat
    let v: CGFloat
    let w: CGFloat
    let h: CGFloat
    let d: CGFloat

    var front: CGRect { CGRect(x: u + d, y: v + d, width: w, height: h) }
    var back: CGRect { CGRect(x: u + w + 2 * d, y: v + d, width: w, height: h) }
    var rightMinusX: CGRect { CGRect(x: u, y: v + d, width: d, height: h) }
    var leftPlusX: CGRect { CGRect(x: u + w + d, y: v + d, width: d, height: h) }
    var top: CGRect { CGRect(x: u + d, y: v, width: w, height: d) }
    var bottom: CGRect { CGRect(x: u + w + d, y: v, width: w, height: d) }
}

// MARK: - 常量（照 SkinRenderer.companion）

enum SkinConst {
    static let fov: CGFloat = 50
    static let zoom: CGFloat = 0.9
    static let nearPlane: CGFloat = 0.5
    static let farPlane: CGFloat = 1500
    static let minScale: CGFloat = 0.7
    static let maxScale: CGFloat = 2.0
    static let rotateStep: Float = 2
    static let recenterTau: Float = 0.35
    static let recenterEpsilon: Float = 0.1
    static let squashDepth: Float = 0.08
    static let squashDamping: Float = 10
    static let squashFrequency: Float = 24
    static let squashDuration: Float = 1
    static let squashPivotY: Float = -16

    static func cameraDistance(scale: CGFloat, pullback: Float = 0) -> Float {
        let tanHalf = tan(fov / 2 * .pi / 180)
        let d = 4.5 + 16.5 / tanHalf / zoom / max(minScale, min(maxScale, scale)) + CGFloat(pullback)
        return Float(min(256, max(10, d)))
    }
}

// MARK: - 渲染控制器

final class SkinSceneController: NSObject, SCNSceneRendererDelegate {

    let scene = SCNScene()
    private let model = PlayerModel()
    private var wrapper = SCNNode()

    private var animation: PlayerAnimation = WalkingAnimation()
    private var lastTime: TimeInterval = 0
    private var elapsed: Float = 0
    private var squashStart: Float = -1

    private(set) var scale: CGFloat = 1
    private var rotationX: Float = 0
    private var rotationY: Float = 0
    private var recentering = false

    private weak var cameraNode: SCNNode?

    func build(skinName: String, animationIndex: Int) {
        scene.background.contents = UIColor.clear

        guard let skin = SkinScene.loadSkin(skinName) else { return }

        // 层级：root(wrapper) → scale → inner → parts
        wrapper.name = "wrapper"
        scene.rootNode.addChildNode(wrapper)

        let scaleNode = SCNNode()
        scaleNode.name = "scale"
        wrapper.addChildNode(scaleNode)

        let inner = SCNNode()
        inner.name = "inner"
        scaleNode.addChildNode(inner)

        let armW: CGFloat = model.slim ? 3 : 4
        let armOverlayW: CGFloat = model.slim ? 3.5 : 4.5

        // 第一层
        attach(inner, model.head, skin: skin, size: (8, 8, 8),
               offset: SCNVector3(0, model.headMeshOffsetY, 0),
               uv: BoxUV(u: 0, v: 0, w: 8, h: 8, d: 8))
        attach(inner, model.body, skin: skin, size: (8, 12, 4), offset: SCNVector3Zero,
               uv: BoxUV(u: 16, v: 16, w: 8, h: 12, d: 4))
        attach(inner, model.rightArm, skin: skin, size: (Float(armW), 12, 4), offset: SCNVector3Zero,
               uv: BoxUV(u: 40, v: 16, w: armW, h: 12, d: 4))
        attach(inner, model.leftArm, skin: skin, size: (Float(armW), 12, 4), offset: SCNVector3Zero,
               uv: BoxUV(u: 32, v: 48, w: armW, h: 12, d: 4))
        attach(inner, model.rightLeg, skin: skin, size: (4, 12, 4), offset: SCNVector3Zero,
               uv: BoxUV(u: 0, v: 16, w: 4, h: 12, d: 4))
        attach(inner, model.leftLeg, skin: skin, size: (4, 12, 4), offset: SCNVector3Zero,
               uv: BoxUV(u: 16, v: 48, w: 4, h: 12, d: 4))

        // pivot（PlayerModel.init）：臂 ±1/±0.5、腿 -6
        model.rightArm.pivot = SCNVector3(model.slim ? -0.5 : -1, -4, 0)
        model.leftArm.pivot = SCNVector3(model.slim ? 0.5 : 1, -4, 0)
        model.rightLeg.pivot = SCNVector3(0, -6, 0)
        model.leftLeg.pivot = SCNVector3(0, -6, 0)
        model.cape.rot.y = Float.pi

        // 第二层：体素化（等价 SolidSkinLayer），挂在同一部件节点下
        addSolidLayer(model.head, skin: skin,
                      def: (8, 8, 8, 32, 0),
                      min: SCNVector3(-4.5, -4.5, -4.5), max: SCNVector3(4.5, 4.5, 4.5),
                      offset: SCNVector3(0, model.headMeshOffsetY, 0))
        addSolidLayer(model.body, skin: skin,
                      def: (8, 12, 4, 16, 32),
                      min: SCNVector3(-4.25, -6.25, -2.25), max: SCNVector3(4.25, 6.25, 2.25),
                      offset: SCNVector3Zero)
        addSolidLayer(model.rightArm, skin: skin,
                      def: (Int(armW), 12, 4, 40, 32),
                      min: SCNVector3(-Float(armOverlayW) / 2, -6.25, -2.25),
                      max: SCNVector3(Float(armOverlayW) / 2, 6.25, 2.25),
                      offset: SCNVector3Zero)
        addSolidLayer(model.leftArm, skin: skin,
                      def: (Int(armW), 12, 4, 48, 48),
                      min: SCNVector3(-Float(armOverlayW) / 2, -6.25, -2.25),
                      max: SCNVector3(Float(armOverlayW) / 2, 6.25, 2.25),
                      offset: SCNVector3Zero)
        addSolidLayer(model.rightLeg, skin: skin,
                      def: (4, 12, 4, 0, 32),
                      min: SCNVector3(-2.25, -6.25, -2.25), max: SCNVector3(2.25, 6.25, 2.25),
                      offset: SCNVector3Zero)
        addSolidLayer(model.leftLeg, skin: skin,
                      def: (4, 12, 4, 0, 48),
                      min: SCNVector3(-2.25, -6.25, -2.25), max: SCNVector3(2.25, 6.25, 2.25),
                      offset: SCNVector3Zero)

        // 相机
        let camera = SCNCamera()
        camera.fieldOfView = SkinConst.fov
        camera.zNear = Double(SkinConst.nearPlane)
        camera.zFar = Double(SkinConst.farPlane)
        let camNode = SCNNode()
        camNode.name = "camera"
        camNode.camera = camera
        camNode.position = SCNVector3(0, 0, SkinConst.cameraDistance(scale: 1))
        camNode.look(at: SCNVector3(0, 0, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        scene.rootNode.addChildNode(camNode)
        cameraNode = camNode

        setAnimation(index: animationIndex)
        model.resetJoints()
        model.applyPose(to: wrapper)
    }

    func setAnimation(index: Int) {
        switch index {
        case 0: animation = WalkingAnimation()
        case 1: animation = IdleAnimation()
        case 2: animation = RunningAnimation()
        case 3: animation = FlyingAnimation()
        case 4: animation = WaveAnimation()
        case 5: animation = HitAnimation()
        case 6: animation = SwimAnimation()
        case 7: animation = CrouchAnimation()
        case 8: animation = SpinJumpAnimation()
        case 9: animation = HandsUpJumpingAnimation()
        default: animation = HandsUpRunningAnimation()
        }
        model.resetJoints()
        model.progressState = 0
    }

    // MARK: 手势

    func rotate(dx: Float, dy: Float) {
        recentering = false
        if abs(dx) >= 1 { rotationY += SkinConst.rotateStep * dx }
        if abs(dy) >= 1 { rotationX += SkinConst.rotateStep * dy }
    }

    func endDrag() { recentering = true }

    func squashTap() { squashStart = elapsed }

    func setScale(_ value: CGFloat) {
        scale = min(SkinConst.maxScale, max(SkinConst.minScale, value))
    }

    // MARK: 渲染循环

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        if lastTime == 0 { lastTime = time; return }
        let dt = Float(min(0.1, time - lastTime))
        lastTime = time
        elapsed += dt

        // 回正
        if recentering {
            rotationY = wrapDegrees(rotationY)
            rotationX = wrapDegrees(rotationX)
            let nextYaw = rotationY * exp(-dt / SkinConst.recenterTau)
            let nextPitch = rotationX * exp(-dt / SkinConst.recenterTau)
            rotationY = abs(nextYaw) < SkinConst.recenterEpsilon ? 0 : nextYaw
            rotationX = abs(nextPitch) < SkinConst.recenterEpsilon ? 0 : nextPitch
            if rotationY == 0 && rotationX == 0 { recentering = false }
        }

        // 动画
        animation.animate(model)
        model.progressState += dt * animation.speed

        // 压扁 + 拖拽旋转（先存原值，套用后还原，避免累积）
        let keepScaleY = model.rootScaleY
        let keepScaleXZ = model.rootScaleXZ
        let keepRotX = model.rootRotationX
        let keepRotY = model.rootRotationY
        if let s = currentSquash() {
            model.rootScaleY *= s
            model.rootScaleXZ *= 1 + (1 - s) * 0.5
        }
        model.rootRotationX = keepRotX + rotationX * .pi / 180
        model.rootRotationY = keepRotY + rotationY * .pi / 180
        model.applyPose(to: wrapper)
        model.rootScaleY = keepScaleY
        model.rootScaleXZ = keepScaleXZ
        model.rootRotationX = keepRotX
        model.rootRotationY = keepRotY

        if let cam = cameraNode {
            cam.position = SCNVector3(0, 0, SkinConst.cameraDistance(scale: scale,
                                                                    pullback: animation.cameraPullback))
        }
    }

    private func currentSquash() -> Float? {
        guard squashStart >= 0 else { return nil }
        let t = elapsed - squashStart
        if t > SkinConst.squashDuration {
            squashStart = -1
            return nil
        }
        return 1 - SkinConst.squashDepth * exp(-SkinConst.squashDamping * t) * cos(SkinConst.squashFrequency * t)
    }

    private func wrapDegrees(_ d: Float) -> Float {
        var w = (d + 180).truncatingRemainder(dividingBy: 360)
        if w < 0 { w += 360 }
        return w - 180
    }

    // MARK: 构建辅助

    private func attach(_ parent: SCNNode, _ part: PlayerModel.Part, skin: CGImage,
                        size: (Float, Float, Float), offset: SCNVector3, uv: BoxUV) {
        let node = SCNNode()
        node.name = part.name

        let box = SCNBox(width: CGFloat(size.0), height: CGFloat(size.1),
                         length: CGFloat(size.2), chamferRadius: 0)
        let rects = [uv.front, uv.leftPlusX, uv.back, uv.rightMinusX, uv.top, uv.bottom]
        box.materials = rects.map { SkinScene.material(skin: skin, rect: $0) }

        let geo = SCNNode(geometry: box)
        // 相对旋转中心（肩/胯）的偏移：pivot + mesh 自身 offset
        geo.position = SCNVector3(part.pivot.x + offset.x,
                                  part.pivot.y + offset.y,
                                  part.pivot.z + offset.z)
        node.addChildNode(geo)

        part.node = node
        parent.addChildNode(node)
    }

    private func addSolidLayer(_ part: PlayerModel.Part, skin: CGImage,
                               def: (Int, Int, Int, Int, Int),
                               min: SCNVector3, max: SCNVector3, offset: SCNVector3) {
        guard let node = part.node else { return }
        let solid = SolidSkinLayer.build(skin: skin,
                                         def: (def.0, def.1, def.2, def.3, def.4),
                                         boundsMin: min, boundsMax: max)
        solid.position = SCNVector3(part.pivot.x + offset.x,
                                    part.pivot.y + offset.y,
                                    part.pivot.z + offset.z)
        node.addChildNode(solid)
    }
}

// MARK: - SwiftUI 包装

struct SkinSceneView: UIViewRepresentable {
    var skinName: String = "alex"
    var animationIndex: Int = 0

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.isPlaying = true
        view.delegate = context.coordinator
        context.coordinator.build(skinName: skinName, animationIndex: animationIndex)
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.scene.rootNode.childNode(withName: "camera", recursively: false)

        view.addGestureRecognizer(SkinGesture.pan(coordinator: context.coordinator))
        view.addGestureRecognizer(SkinGesture.pinch(coordinator: context.coordinator))
        view.addGestureRecognizer(SkinGesture.tap(coordinator: context.coordinator))
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    func makeCoordinator() -> SkinSceneController { SkinSceneController() }
}

// MARK: - 手势（闭包式，避免 selector 绑定问题）

enum SkinGesture {
    static func pan(coordinator: SkinSceneController) -> UIPanGestureRecognizer {
        let g = ClosurePan { gesture, view in
            let t = gesture.translation(in: view)
            let density = UIScreen.main.scale
            coordinator.rotate(dx: Float(t.x / density), dy: Float(t.y / density))
            gesture.setTranslation(.zero, in: view)
            if gesture.state == .ended || gesture.state == .cancelled {
                coordinator.endDrag()
            }
        }
        g.cancelsTouchesInView = false
        return g
    }

    static func pinch(coordinator: SkinSceneController) -> UIPinchGestureRecognizer {
        let g = ClosurePinch { gesture in
            coordinator.setScale(gesture.scale)
        }
        g.cancelsTouchesInView = false
        return g
    }

    static func tap(coordinator: SkinSceneController) -> UITapGestureRecognizer {
        ClosureTap { coordinator.squashTap() }
    }
}

final class ClosurePan: UIPanGestureRecognizer {
    private let handler: (UIPanGestureRecognizer, UIView) -> Void
    init(_ handler: @escaping (UIPanGestureRecognizer, UIView) -> Void) {
        self.handler = handler
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(fire))
    }
    @objc private func fire(_ g: UIPanGestureRecognizer) {
        handler(g, g.view ?? UIView())
    }
}

final class ClosurePinch: UIPinchGestureRecognizer {
    private let handler: (UIPinchGestureRecognizer) -> Void
    init(_ handler: @escaping (UIPinchGestureRecognizer) -> Void) {
        self.handler = handler
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(fire))
    }
    @objc private func fire(_ g: UIPinchGestureRecognizer) { handler(g) }
}

final class ClosureTap: UITapGestureRecognizer {
    private let handler: () -> Void
    init(_ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(fire))
    }
    @objc private func fire() { handler() }
}

// MARK: - 场景工具

enum SkinScene {
    static func material(skin: CGImage, rect: CGRect) -> SCNMaterial {
        let m = SCNMaterial()
        if let cropped = skin.cropping(to: rect) {
            m.diffuse.contents = UIImage(cgImage: cropped)
        } else {
            m.diffuse.contents = UIColor.clear
        }
        m.lightingModel = .constant
        m.isDoubleSided = false
        m.blendMode = .alpha
        m.writesToDepthBuffer = true
        m.diffuse.magnificationFilter = .nearest
        m.diffuse.minificationFilter = .nearest
        m.diffuse.mipFilter = .none
        m.diffuse.wrapS = .clamp
        m.diffuse.wrapT = .clamp
        m.shaderModifiers = [
            .fragment: """
            #pragma transparent
            #pragma body
            if (_output.color.a < 0.1) { discard_fragment(); }
            """
        ]
        return m
    }

    static func loadSkin(_ name: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else { return nil }
        return image.cgImage
    }
}
