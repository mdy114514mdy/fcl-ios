//
//  SolidSkinLayer.swift
//  第二层体素化（等价上游 SolidSkinLayer）：把 overlay 的每个不透明像素挤成体素，
//  并按面朝向施加方向光照（上游：0.70 + 0.42 * max(dot(n, normalize(2,4,3)), 0)）。
//

import SceneKit
import UIKit

enum SolidSkinLayer {

    /// 面朝向 → 光照系数（近似上游公式，n 归一化 (2,4,3)）
    private static let lightUp: CGFloat = 0.70 + 0.42 * 0.743
    private static let lightDown: CGFloat = 0.70
    private static let lightFront: CGFloat = 0.70 + 0.42 * 0.557
    private static let lightBack: CGFloat = 0.70
    private static let lightSide: CGFloat = 0.70 + 0.42 * 0.371

    /// 为第二层生成体素节点
    /// - Parameters:
    ///   - skin: 64×64 皮肤
    ///   - def: (w, h, d, u, v) —— 皮肤规范 UV 矩形
    ///   - bounds: 盒子包围盒（第二层几何）
    static func build(skin: CGImage,
                      def: (w: Int, h: Int, d: Int, u: Int, v: Int),
                      boundsMin: SCNVector3,
                      boundsMax: SCNVector3) -> SCNNode {

        let root = SCNNode()
        let voxel = SCNVector3(
            (boundsMax.x - boundsMin.x) / Float(def.w),
            (boundsMax.y - boundsMin.y) / Float(def.h),
            (boundsMax.z - boundsMin.z) / Float(def.d)
        )

        // 1) 采样六个面，收集体素（用 Set 去重）
        var voxels = Set<Int>()
        var colors: [Int: UIColor] = [:]

        for face in 0..<6 {
            let (fw, fh) = faceSize(face, w: def.w, h: def.h, d: def.d)
            for v in 0..<fh {
                for u in 0..<fw {
                    guard let px = pixel(skin: skin, face: face, u: u, v: v,
                                         def: def, fw: fw, fh: fh) else { continue }
                    if px.a < 0.1 { continue }
                    let key = voxelKey(px.x, px.y, px.z)
                    voxels.insert(key)
                    if colors[key] == nil {
                        colors[key] = UIColor(red: px.r, green: px.g, blue: px.b, alpha: 1)
                    }
                }
            }
        }

        // 2) 每个体素一个盒子（尺寸略小于体素，保留像素缝）
        let size = SCNVector3(voxel.x * 0.98, voxel.y * 0.98, voxel.z * 0.98)
        for key in voxels {
            let (x, y, z) = unkey(key)
            let color = colors[key] ?? .white

            let materials = [
                litMaterial(color, factor: lightFront),
                litMaterial(color, factor: lightSide),
                litMaterial(color, factor: lightBack),
                litMaterial(color, factor: lightBack),
                litMaterial(color, factor: lightUp),
                litMaterial(color, factor: lightDown)
            ]

            let box = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y),
                             length: CGFloat(size.z), chamferRadius: 0)
            box.materials = materials

            let node = SCNNode(geometry: box)
            node.position = SCNVector3(
                boundsMin.x + (Float(x) + 0.5) * voxel.x,
                boundsMin.y + (Float(y) + 0.5) * voxel.y,
                boundsMin.z + (Float(z) + 0.5) * voxel.z
            )
            root.addChildNode(node)
        }
        return root
    }

    // MARK: - 采样

    private struct Pixel {
        let x: Int, y: Int, z: Int
        let r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat
    }

    private static func faceSize(_ face: Int, w: Int, h: Int, d: Int) -> (Int, Int) {
        // 0 前 1 后 2 右 3 左 4 上 5 下
        switch face {
        case 0, 1: return (w, h)
        case 2, 3: return (d, h)
        default: return (w, d)
        }
    }

    private static func pixel(skin: CGImage, face: Int, u: Int, v: Int,
                              def: (w: Int, h: Int, d: Int, u: Int, v: Int),
                              fw: Int, fh: Int) -> Pixel? {
        // UV 矩形（与 BoxUV 一致）
        let rect: (Int, Int)
        switch face {
        case 0: rect = (def.u + def.d, def.v + def.d)                 // 前
        case 1: rect = (def.u + def.w + 2 * def.d, def.v + def.d)     // 后
        case 2: rect = (def.u, def.v + def.d)                          // 右(-X)
        case 3: rect = (def.u + def.w + def.d, def.v + def.d)         // 左(+X)
        case 4: rect = (def.u + def.d, def.v)                          // 上
        default: rect = (def.u + def.w + def.d, def.v)                 // 下
        }
        let sx = rect.0 + u
        let sy = rect.1 + v
        guard let color = colorAt(skin, x: sx, y: sy) else { return nil }

        // 体素坐标：把面坐标映射回盒子内的 (x,y,z)
        var x = 0, y = 0, z = 0
        switch face {
        case 0: x = u; y = fh - 1 - v; z = def.d - 1        // 前 → z 最外
        case 1: x = fw - 1 - u; y = fh - 1 - v; z = 0       // 后
        case 2: x = 0; y = fh - 1 - v; z = u                // 右
        case 3: x = def.w - 1; y = fh - 1 - v; z = fw - 1 - u // 左
        case 4: x = u; y = def.h - 1; z = v                  // 上
        default: x = u; y = 0; z = fw - 1 - v                // 下
        }
        return Pixel(x: x, y: y, z: z, r: color.0, g: color.1, b: color.2, a: color.3)
    }

    private static func colorAt(_ image: CGImage, x: Int, y: Int) -> (CGFloat, CGFloat, CGFloat, CGFloat)? {
        guard x >= 0, y >= 0, x < image.width, y < image.height else { return nil }
        guard let cropped = image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else { return nil }
        var px = [UInt8](repeating: 0, count: 4)
        guard let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8,
                                  bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (CGFloat(px[0]) / 255, CGFloat(px[1]) / 255, CGFloat(px[2]) / 255, CGFloat(px[3]) / 255)
    }

    // MARK: - 工具

    private static func voxelKey(_ x: Int, _ y: Int, _ z: Int) -> Int {
        (x & 0xFF) | ((y & 0xFF) << 8) | ((z & 0xFF) << 16)
    }

    private static func unkey(_ key: Int) -> (Int, Int, Int) {
        (key & 0xFF, (key >> 8) & 0xFF, (key >> 16) & 0xFF)
    }

    private static func litMaterial(_ color: UIColor, factor: CGFloat) -> SCNMaterial {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let lit = UIColor(red: min(1, r * factor), green: min(1, g * factor),
                          blue: min(1, b * factor), alpha: 1)
        let m = SCNMaterial()
        m.diffuse.contents = lit
        m.lightingModel = .constant
        m.isDoubleSided = false
        return m
    }
}
