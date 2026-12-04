//
//  PlayerModel.swift
//  逐项转译 FCL 的 PlayerModel：六部件 base 坐标、pivot、整体变换（root*）。
//  单位与上游一致（皮肤像素），由渲染层直接按像素建盒子。
//

import SceneKit

final class PlayerModel {

    final class Part {
        let name: String
        let base: SCNVector3
        var pos: SCNVector3
        var rot: SCNVector3 = SCNVector3Zero
        var pivot: SCNVector3 = SCNVector3Zero
        weak var node: SCNNode?

        init(name: String, base: SCNVector3) {
            self.name = name
            self.base = base
            self.pos = base
        }

        func reset() {
            pos = base
            rot = SCNVector3Zero
        }

        /// 把 pos/rot/pivot 写回场景节点（节点以 pivot 为旋转中心：position = pos + pivot，内容再偏移 -pivot）
        func apply() {
            guard let node else { return }
            node.position = SCNVector3(pos.x + pivot.x, pos.y + pivot.y, pos.z + pivot.z)
            node.eulerAngles = SCNVector3(rot.x, rot.y, rot.z)
        }
    }

    let head = Part(name: "head", base: SCNVector3(0, 8, 0))
    let body = Part(name: "body", base: SCNVector3(0, 2, 0))
    let rightArm = Part(name: "rightArm", base: SCNVector3(-5, 6, 0))
    let leftArm = Part(name: "leftArm", base: SCNVector3(5, 6, 0))
    let rightLeg = Part(name: "rightLeg", base: SCNVector3(-1.9, -4, -0.1))
    let leftLeg = Part(name: "leftLeg", base: SCNVector3(1.9, -4, -0.1))
    let cape = Part(name: "cape", base: SCNVector3(0, 8, -2))

    /// head 的首个 mesh 有 offsetY = 4（PlayerModel 里 Mesh(offsetY = 4f)）
    let headMeshOffsetY: Float = 4

    var rootX: Float = 0
    var rootY: Float = 0
    var rootZ: Float = 0
    var rootRotationX: Float = 0
    var rootRotationY: Float = 0
    var rootRotationZ: Float = 0
    var rootScaleY: Float = 1
    var rootScaleXZ: Float = 1

    var slim = true

    /// 当前动画进度（秒），由 SkinView 累加
    var progressState: Float = 0

    var allParts: [Part] { [head, body, rightArm, leftArm, rightLeg, leftLeg] }

    /// 对应 PlayerModel.resetJoints()
    func resetJoints() {
        allParts.forEach { $0.reset() }
        cape.reset()
        cape.rot.y = Float.pi
        rootX = 0; rootY = 0; rootZ = 0
        rootRotationX = 0; rootRotationY = 0; rootRotationZ = 0
        rootScaleY = 1; rootScaleXZ = 1
    }

    /// 把当前姿态写进场景：wrapper(root 变换) → 各部件
    func applyPose(to wrapper: SCNNode) {
        // 整体：位移 + 旋转 + 形变（以脚底 y=-16 为支点）
        wrapper.position = SCNVector3(rootX, rootY, rootZ)
        wrapper.eulerAngles = SCNVector3(rootRotationX, rootRotationY, rootRotationZ)

        // 形变单独作用在一个子节点上，避免影响位移/旋转
        if let scaleNode = wrapper.childNodes.first(where: { $0.name == "scale" }) {
            scaleNode.position = SCNVector3(0, -16, 0)
            scaleNode.scale = SCNVector3(rootScaleXZ, rootScaleY, rootScaleXZ)
            if let inner = scaleNode.childNodes.first(where: { $0.name == "inner" }) {
                inner.position = SCNVector3(0, 16, 0)
            }
        }

        allParts.forEach { $0.apply() }
        cape.apply()
    }
}
