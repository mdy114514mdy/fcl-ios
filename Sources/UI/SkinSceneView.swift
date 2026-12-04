//
//  SkinSceneView.swift
//  按 FCL 的 PlayerModel / BoxMesh 逐项转译的 3D 皮肤渲染：
//  - 盒式模型尺寸、部件 base 位置、UV 矩形公式全部来自上游
//  - UV 公式（同 skinview3d）：右(u,v+d) 前(u+d,v+d) 左(u+w+d,v+d) 后(u+w+2d,v+d) 上(u+d,v) 下(u+w+d,v)
//  - 第二层（帽子/外套/袖子/裤腿）几何放大但 UV 仍按原始尺寸偏移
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
    var right: CGRect { CGRect(x: u, y: v + d, width: d, height: h) }
    var left: CGRect { CGRect(x: u + w + d, y: v + d, width: d, height: h) }
    var top: CGRect { CGRect(x: u + d, y: v, width: w, height: d) }
    var bottom: CGRect { CGRect(x: u + w + d, y: v, width: w, height: d) }
}

// MARK: - UIViewRepresentable

struct SkinSceneView: UIViewRepresentable {
    /// 皮肤贴图（64×64 或 64×32 legacy）
    var skinName: String = "steve"

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = false
        view.scene = SkinScene.build(skinName: skinName, coordinator: context.coordinator)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        weak var root: SCNNode?
    }
}

// MARK: - 场景

enum SkinScene {

    /// 皮肤像素单位 → 场景单位（16 像素 = 1 单位，与上游一致的高度比例）
    static let unit: CGFloat = 1.0 / 16.0

    static func build(skinName: String, coordinator: SkinSceneView.Coordinator) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        guard let skinImage = loadSkin(skinName) else { return scene }

        let root = SCNNode()
        root.position = SCNVector3(0, 0, 0)
        scene.rootNode.addChildNode(root)
        coordinator.root = root

        // 部件：base(x,y,z)、尺寸、UV 起点、UV 尺寸（第二层给几何放大量）
        addPart(root, skin: skinImage,
                base: (0, 8, 0), size: (8, 8, 8), uv: (0, 0, 8, 8, 8))

        addPart(root, skin: skinImage,
                base: (0, 2, 0), size: (8, 12, 4), uv: (16, 16, 8, 12, 4))

        addPart(root, skin: skinImage,
                base: (-5, 6, 0), size: (4, 12, 4), uv: (40, 16, 4, 12, 4))

        addPart(root, skin: skinImage,
                base: (5, 6, 0), size: (4, 12, 4), uv: (32, 48, 4, 12, 4))

        addPart(root, skin: skinImage,
                base: (-1.9, -4, -0.1), size: (4, 12, 4), uv: (0, 16, 4, 12, 4))

        addPart(root, skin: skinImage,
                base: (1.9, -4, -0.1), size: (4, 12, 4), uv: (16, 48, 4, 12, 4))

        // 第二层 overlay（几何放大 0.5 像素、UV 仍按原始尺寸）
        addOverlay(root, skin: skinImage,
                   base: (0, 8, 0), size: (9, 9, 9), uv: (32, 0, 8, 8, 8))
        addOverlay(root, skin: skinImage,
                   base: (0, 2, 0), size: (8.5, 12.5, 4.5), uv: (16, 32, 8, 12, 4))
        addOverlay(root, skin: skinImage,
                   base: (-5, 6, 0), size: (4.5, 12.5, 4.5), uv: (40, 32, 4, 12, 4))
        addOverlay(root, skin: skinImage,
                   base: (5, 6, 0), size: (4.5, 12.5, 4.5), uv: (48, 48, 4, 12, 4))
        addOverlay(root, skin: skinImage,
                   base: (-1.9, -4, -0.1), size: (4.5, 12.5, 4.5), uv: (0, 32, 4, 12, 4))
        addOverlay(root, skin: skinImage,
                   base: (1.9, -4, -0.1), size: (4.5, 12.5, 4.5), uv: (0, 48, 4, 12, 4))

        // 相机：正前方略高，看向角色上半身（与截图一致的取景）
        let camera = SCNCamera()
        camera.fieldOfView = 32
        camera.zNear = 0.1
        camera.zFar = 200
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 9 * unit + 0.9, 2.35)
        cameraNode.look(at: SCNVector3(0, 8 * unit, 0))
        scene.rootNode.addChildNode(cameraNode)

        // 光照：环境 + 正面主光 + 背面补光（平涂感，避免高光）
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 780
        scene.rootNode.addChildNode(ambient)

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 420
        key.light?.castsShadow = false
        key.eulerAngles = SCNVector3(-0.5, 0.6, 0)
        scene.rootNode.addChildNode(key)

        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = 220
        rim.eulerAngles = SCNVector3(0.4, 3.6, 0)
        scene.rootNode.addChildNode(rim)

        return scene
    }

    // MARK: 部件

    private static func addPart(_ parent: SCNNode, skin: CGImage,
                                base: (CGFloat, CGFloat, CGFloat),
                                size: (CGFloat, CGFloat, CGFloat),
                                uv: (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)) {
        let node = boxNode(skin: skin, size: size, uv: uv, opacity: 1)
        node.position = SCNVector3(base.0 * unit, base.1 * unit, base.2 * unit)
        parent.addChildNode(node)
    }

    private static func addOverlay(_ parent: SCNNode, skin: CGImage,
                                   base: (CGFloat, CGFloat, CGFloat),
                                   size: (CGFloat, CGFloat, CGFloat),
                                   uv: (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)) {
        let node = boxNode(skin: skin, size: size, uv: uv, opacity: 1)
        node.position = SCNVector3(base.0 * unit, base.1 * unit, base.2 * unit)
        // 第二层贴图为透明像素占多数，按 alpha 叠加
        parent.addChildNode(node)
    }

    private static func boxNode(skin: CGImage,
                                size: (CGFloat, CGFloat, CGFloat),
                                uv: (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat),
                                opacity: CGFloat) -> SCNNode {
        let box = SCNBox(
            width: size.0 * unit,
            height: size.1 * unit,
            length: size.2 * unit,
            chamferRadius: 0
        )

        let rects = BoxUV(u: uv.0, v: uv.1, w: uv.2, h: uv.3, d: uv.4)
        // SceneKit 材质顺序：front(+Z) right(+X) back(-Z) left(-X) top(+Y) bottom(-Y)
        // FCL 的「右」是 -X、「左」是 +X，所以这里 swap：SceneKit right ← FCL left
        let order: [CGRect] = [rects.front, rects.left, rects.back, rects.right, rects.top, rects.bottom]
        box.materials = order.map { material(skin: skin, rect: $0, opacity: opacity) }

        let node = SCNNode(geometry: box)
        return node
    }

    private static func material(skin: CGImage, rect: CGRect, opacity: CGFloat) -> SCNMaterial {
        let m = SCNMaterial()
        if let cropped = skin.cropping(to: rect) {
            m.diffuse.contents = UIImage(cgImage: cropped)
        } else {
            m.diffuse.contents = UIColor.clear
        }
        m.lightingModel = .constant
        m.isDoubleSided = false
        m.transparency = opacity
        m.transparencyMode = .aOne
        m.blendMode = .alpha
        m.writesToDepthBuffer = true
        // 像素风：最近邻采样
        m.diffuse.magnificationFilter = .nearest
        m.diffuse.minificationFilter = .nearest
        m.diffuse.mipFilter = .none
        m.diffuse.wrapS = .clamp
        m.diffuse.wrapT = .clamp
        return m
    }

    // MARK: 贴图

    static func loadSkin(_ name: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else { return nil }
        return image.cgImage
    }
}
