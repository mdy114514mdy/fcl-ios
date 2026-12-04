//
//  SkinSceneView.swift
//  逐项转译 FCL 的 SkinRenderer + PlayerModel + BoxMesh：
//  模型尺寸/部件位置/UV 公式/pivot/slim 切换/相机距离/FOV/alpha 丢弃，全部照上游常量。
//

import SceneKit
import SwiftUI
import UIKit

// MARK: - UV（同 BoxMesh.build 的 face 数组）

struct BoxUV {
    let u: CGFloat
    let v: CGFloat
    let w: CGFloat   // uv 宽
    let h: CGFloat   // uv 高
    let d: CGFloat   // uv 深

    var front: CGRect { CGRect(x: u + d, y: v + d, width: w, height: h) }
    var back: CGRect { CGRect(x: u + w + 2 * d, y: v + d, width: w, height: h) }
    /// FCL 的「右」是 -X
    var rightMinusX: CGRect { CGRect(x: u, y: v + d, width: d, height: h) }
    /// FCL 的「左」是 +X
    var leftPlusX: CGRect { CGRect(x: u + w + d, y: v + d, width: d, height: h) }
    var top: CGRect { CGRect(x: u + d, y: v, width: w, height: d) }
    var bottom: CGRect { CGRect(x: u + w + d, y: v, width: w, height: d) }
}

// MARK: - 场景常量（照 SkinRenderer.companion）

enum SkinConst {
    static let fov: CGFloat = 50
    static let zoom: CGFloat = 0.9
    static let nearPlane: CGFloat = 0.5
    static let farPlane: CGFloat = 1500
    static let skinTextureWidth: CGFloat = 64
    static let skinTextureHeight: CGFloat = 64

    /// cameraDistance = 4.5 + 16.5 / tan(fov/2) / zoom / scale，clamp 10..256
    static func cameraDistance(scale: CGFloat = 1) -> CGFloat {
        let tanHalf = tan(fov / 2 * .pi / 180)
        let d = 4.5 + 16.5 / tanHalf / zoom / max(0.7, min(2.0, scale))
        return min(256, max(10, d))
    }
}

// MARK: - UIViewRepresentable

struct SkinSceneView: UIViewRepresentable {
    var skinName: String = "alex"
    var slim: Bool = true

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.isPlaying = false
        view.antialiasingMode = .multisampling4X
        view.scene = SkinScene.build(skinName: skinName, slim: slim)
        view.pointOfView = view.scene?.rootNode.childNode(withName: "camera", recursively: false)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}
}

// MARK: - 场景

enum SkinScene {

    static func build(skinName: String, slim: Bool) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear

        guard let skin = loadSkin(skinName) else { return scene }

        let root = SCNNode()
        root.name = "player"
        scene.rootNode.addChildNode(root)

        let armW: CGFloat = slim ? 3 : 4
        let armOverlayW: CGFloat = slim ? 3.5 : 4.5
        let armPivotX: CGFloat = slim ? 0.5 : 1

        // head：base(0,8,0)，Mesh offsetY 4
        addBox(root, skin: skin, size: (8, 8, 8), pos: (0, 8 + 4, 0),
               uv: BoxUV(u: 0, v: 0, w: 8, h: 8, d: 8))
        // body：base(0,2,0)
        addBox(root, skin: skin, size: (8, 12, 4), pos: (0, 2, 0),
               uv: BoxUV(u: 16, v: 16, w: 8, h: 12, d: 4))
        // rightArm：base(-5,6,0)，FCL 的右臂在 -X
        addBox(root, skin: skin, size: (armW, 12, 4), pos: (-5, 6, 0),
               uv: BoxUV(u: 40, v: 16, w: armW, h: 12, d: 4))
        // leftArm：base(5,6,0)
        addBox(root, skin: skin, size: (armW, 12, 4), pos: (5, 6, 0),
               uv: BoxUV(u: 32, v: 48, w: armW, h: 12, d: 4))
        // rightLeg / leftLeg：base(±1.9,-4,-0.1)
        addBox(root, skin: skin, size: (4, 12, 4), pos: (-1.9, -4, -0.1),
               uv: BoxUV(u: 0, v: 16, w: 4, h: 12, d: 4))
        addBox(root, skin: skin, size: (4, 12, 4), pos: (1.9, -4, -0.1),
               uv: BoxUV(u: 16, v: 48, w: 4, h: 12, d: 4))

        // 第二层 overlay：几何放大、UV 仍按原始尺寸偏移
        addBox(root, skin: skin, size: (9, 9, 9), pos: (0, 8 + 4, 0),
               uv: BoxUV(u: 32, v: 0, w: 8, h: 8, d: 8))
        addBox(root, skin: skin, size: (8.5, 12.5, 4.5), pos: (0, 2, 0),
               uv: BoxUV(u: 16, v: 32, w: 8, h: 12, d: 4))
        addBox(root, skin: skin, size: (armOverlayW, 12.5, 4.5), pos: (-5, 6, 0),
               uv: BoxUV(u: 40, v: 32, w: armW, h: 12, d: 4))
        addBox(root, skin: skin, size: (armOverlayW, 12.5, 4.5), pos: (5, 6, 0),
               uv: BoxUV(u: 48, v: 48, w: armW, h: 12, d: 4))
        addBox(root, skin: skin, size: (4.5, 12.5, 4.5), pos: (-1.9, -4, -0.1),
               uv: BoxUV(u: 0, v: 32, w: 4, h: 12, d: 4))
        addBox(root, skin: skin, size: (4.5, 12.5, 4.5), pos: (1.9, -4, -0.1),
               uv: BoxUV(u: 0, v: 48, w: 4, h: 12, d: 4))

        // 相机：+Z 轴，看向原点，fov 50 / near 0.5 / far 1500
        let camera = SCNCamera()
        camera.fieldOfView = SkinConst.fov
        camera.zNear = Double(SkinConst.nearPlane)
        camera.zFar = Double(SkinConst.farPlane)
        camera.usesOrthographicProjection = false
        let camNode = SCNNode()
        camNode.name = "camera"
        camNode.camera = camera
        camNode.position = SCNVector3(0, 0, SkinConst.cameraDistance())
        camNode.look(at: SCNVector3(0, 0, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        scene.rootNode.addChildNode(camNode)

        // 面片是 unlit（Shader 里 uLightMix=0 → light=1），这里用 constant 光照模型等价
        return scene
    }

    // MARK: 盒子

    private static func addBox(_ parent: SCNNode, skin: CGImage,
                               size: (CGFloat, CGFloat, CGFloat),
                               pos: (CGFloat, CGFloat, CGFloat),
                               uv: BoxUV) {
        let box = SCNBox(width: size.0, height: size.1, length: size.2, chamferRadius: 0)
        // SceneKit 面序：front(+Z) right(+X) back(-Z) left(-X) top(+Y) bottom(-Y)
        // FCL：前(+Z) 后(-Z) 右(-X) 左(+X) 上(+Y) 下(-Y) → 右/左互换
        let rects = [uv.front, uv.leftPlusX, uv.back, uv.rightMinusX, uv.top, uv.bottom]
        box.materials = rects.map { makeMaterial(skin: skin, rect: $0) }

        let node = SCNNode(geometry: box)
        node.position = SCNVector3(pos.0, pos.1, pos.2)
        parent.addChildNode(node)
    }

    private static func makeMaterial(skin: CGImage, rect: CGRect) -> SCNMaterial {
        let m = SCNMaterial()
        if let cropped = skin.cropping(to: rect) {
            m.diffuse.contents = UIImage(cgImage: cropped)
        } else {
            m.diffuse.contents = UIColor.clear
        }
        // 上游：片元 alpha<0.1 discard；纹理 NEAREST；预乘 alpha 混合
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
