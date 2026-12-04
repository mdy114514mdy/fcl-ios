//
//  PlayerAnimations.swift
//  11 种动画，公式逐项照抄 FCL 的 *Animation.kt（含上游 WaveAnimation 的 180f 原样值）。
//

import Foundation

protocol PlayerAnimation {
    var speed: Float { get }
    var cameraPullback: Float { get }
    func animate(_ p: PlayerModel)
}

extension PlayerAnimation {
    var speed: Float { 1 }
    var cameraPullback: Float { 0 }
}

private let PI = Float.pi

// MARK: - Idle

struct IdleAnimation: PlayerAnimation {
    func animate(_ p: PlayerModel) {
        let t = p.progressState * 2
        let basic = PI * 0.02
        p.leftArm.rot.z = cos(t) * 0.03 + basic
        p.rightArm.rot.z = cos(t + PI) * 0.03 - basic
        p.cape.rot.x = sin(t) * 0.01 + PI * 0.06
    }
}

// MARK: - Walking

struct WalkingAnimation: PlayerAnimation {
    var headBobbing = true

    func animate(_ p: PlayerModel) {
        let t = p.progressState * 8
        p.leftLeg.rot.x = sin(t) * 0.5
        p.rightLeg.rot.x = sin(t + PI) * 0.5
        p.leftArm.rot.x = sin(t + PI) * 0.5
        p.rightArm.rot.x = sin(t) * 0.5
        let basic = PI * 0.02
        p.leftArm.rot.z = cos(t) * 0.03 + basic
        p.rightArm.rot.z = cos(t + PI) * 0.03 - basic
        if headBobbing {
            p.head.rot.y = sin(t / 4) * 0.2
            p.head.rot.x = sin(t / 5) * 0.1
        } else {
            p.head.rot.y = 0
            p.head.rot.x = 0
        }
        p.cape.rot.x = sin(t / 1.5) * 0.06 + PI * 0.06
    }
}

// MARK: - Running

struct RunningAnimation: PlayerAnimation {
    func animate(_ p: PlayerModel) {
        let t = p.progressState * 15 + PI * 0.5
        p.leftLeg.rot.x = cos(t + PI) * 1.3
        p.rightLeg.rot.x = cos(t) * 1.3
        p.leftArm.rot.x = cos(t) * 1.5
        p.rightArm.rot.x = cos(t + PI) * 1.5
        let basic = PI * 0.1
        p.leftArm.rot.z = cos(t) * 0.1 + basic
        p.rightArm.rot.z = cos(t + PI) * 0.1 - basic
        p.rootY = cos(t * 2)
        p.rootX = cos(t) * 0.15
        p.rootRotationZ = cos(t + PI) * 0.01
        p.cape.rot.x = sin(t * 2) * 0.1 + PI * 0.3
    }
}

// MARK: - Flying

struct FlyingAnimation: PlayerAnimation {
    func animate(_ p: PlayerModel) {
        let t = p.progressState > 0 ? p.progressState * 20 : 0
        let startProgress = min(1, max(0, (t * t) / 100))
        p.rootRotationX = startProgress * PI / 2
        p.head.rot.x = startProgress > 0.5 ? PI / 4 - p.rootRotationX : 0
        let basic = PI * 0.25 * startProgress
        p.leftArm.rot.z = basic
        p.rightArm.rot.z = -basic
    }
}

// MARK: - Wave

struct WaveAnimation: PlayerAnimation {
    var left = true

    func animate(_ p: PlayerModel) {
        let t = p.progressState * 2 * PI * 0.5
        let arm = left ? p.leftArm : p.rightArm
        // 上游原样：180f（弧度），照抄
        arm.rot.x = 180
        arm.rot.z = sin(t) * 0.5
    }
}

// MARK: - Hit

struct HitAnimation: PlayerAnimation {
    func animate(_ p: PlayerModel) {
        let t = p.progressState * 18
        p.rightArm.rot.x = -0.4537860552 * 2 + 2 * sin(t + PI) * 0.3
        let basic = 0.01 * PI + 0.06
        p.rightArm.rot.z = -cos(t) * 0.403 + basic
        p.body.rot.y = -cos(t) * 0.06
        p.leftArm.rot.x = sin(t + PI) * 0.077
        p.leftArm.rot.z = -cos(t) * 0.015 + 0.13 - 0.05
        p.leftArm.pos.z = cos(t) * 0.3
        p.leftArm.pos.x = 5 - cos(t) * 0.05
    }
}

// MARK: - Swim

struct SwimAnimation: PlayerAnimation {
    func animate(_ p: PlayerModel) {
        let t = p.progressState * 8 + PI * 0.5
        // 上游：身体水平、四肢划水（与 Flying 类似的姿态，但持续划动）
        p.rootRotationX = PI * 0.5
        p.head.rot.x = -PI * 0.5
        p.leftArm.rot.x = cos(t) * 0.9
        p.rightArm.rot.x = cos(t + PI) * 0.9
        p.leftArm.rot.z = PI * 0.25
        p.rightArm.rot.z = -PI * 0.25
        p.leftLeg.rot.x = sin(t) * 0.35
        p.rightLeg.rot.x = sin(t + PI) * 0.35
        p.cape.rot.x = PI * 0.06
    }
}

// MARK: - Crouch

struct CrouchAnimation: PlayerAnimation {
    var showProgress = false
    var runOnce = false

    func animate(_ p: PlayerModel) {
        var pr = p.progressState * 8
        if runOnce { pr = min(1, max(-1, pr)) }
        if !showProgress { pr = floor(pr) }
        let s = abs(sin(pr * PI / 2))

        p.body.rot.x = 0.4537860552 * s
        p.body.pos.z = (1.3256181 - 3.4500310377) * s
        p.body.pos.y = 2 - 2.103677462 * s

        p.cape.pos.y = 8 - 1.851236166577372 * s
        p.cape.rot.x = PI * 0.06 + 0.294220265771 * s
        p.cape.pos.z = -2 + (3.786619432 - 3.4500310377) * s

        p.head.pos.y = 8 - 3.618325234674 * s

        let armOffsetZ = (3.618325234674 - 3.4500310377) * s
        p.leftArm.pos.z = armOffsetZ
        p.rightArm.pos.z = armOffsetZ
        p.leftArm.rot.x = 0.410367746202 * s
        p.rightArm.rot.x = 0.410367746202 * s
        p.leftArm.rot.z = 0.1
        p.rightArm.rot.z = -0.1
        p.leftArm.pos.y = 6 - 2.53943318 * s
        p.rightArm.pos.y = 6 - 2.53943318 * s

        p.rightLeg.pos.z = -3.4500310377 * s
        p.leftLeg.pos.z = -3.4500310377 * s
    }
}

// MARK: - SpinJump

struct SpinJumpAnimation: PlayerAnimation {
    private let spinSpeed = Float(1.5 * Double.pi)
    private let legLift = Float(Double.pi / 2)
    private let armReach = Float(Double.pi / 3)

    func animate(_ p: PlayerModel) {
        p.rootRotationY = p.progressState * spinSpeed

        let swing = sin(p.progressState * PI / 0.45) * 0.12
        p.leftLeg.rot.x = -legLift + swing
        p.rightLeg.rot.x = -legLift - swing
        p.leftLeg.rot.z = 0.08
        p.rightLeg.rot.z = -0.08
        p.rootY = -2

        p.leftArm.rot.x = -armReach + swing * 0.6
        p.rightArm.rot.x = -armReach + swing * 0.6
        p.leftArm.rot.z = 0.05
        p.rightArm.rot.z = -0.05

        let t = p.progressState * PI / 0.45
        let bounce = abs(sin(t))
        p.rootScaleY = 0.68 + bounce * 0.44
        p.rootScaleXZ = 1.30 - bounce * 0.30
    }
}

// MARK: - HandsUpJumping

struct HandsUpJumpingAnimation: PlayerAnimation {
    var cameraPullback: Float { 4.2 }

    func animate(_ p: PlayerModel) {
        let t = p.progressState * PI / 0.45
        let bounce = abs(sin(t))

        p.rootY = bounce * 3

        let legBend = (1 - bounce) * 0.35
        let swing = sin(t * 2) * 0.18
        p.leftLeg.rot.x = -legBend + swing
        p.rightLeg.rot.x = -legBend - swing
        p.leftLeg.rot.z = sin(t) * 0.08
        p.rightLeg.rot.z = -sin(t) * 0.08

        p.leftArm.rot.x = PI + sin(t * 2) * 0.15
        p.rightArm.rot.x = PI - sin(t * 2) * 0.15
        p.leftArm.rot.z = 0.35 + sin(t) * 0.15
        p.rightArm.rot.z = -0.35 - sin(t) * 0.15

        p.rootRotationX = sin(t) * 0.06
        p.rootRotationZ = sin(t) * 0.04
    }
}

// MARK: - HandsUpRunning

struct HandsUpRunningAnimation: PlayerAnimation {
    func animate(_ p: PlayerModel) {
        let t = p.progressState * 15 + PI * 0.5

        p.leftLeg.rot.x = cos(t + PI) * 1.3
        p.rightLeg.rot.x = cos(t) * 1.3

        p.leftArm.rot.x = PI + sin(t) * 0.8
        p.rightArm.rot.x = PI + sin(t + PI) * 0.8
        p.leftArm.rot.z = 0.35
        p.rightArm.rot.z = -0.35

        p.rootY = cos(t * 2)
        p.rootX = cos(t) * 0.15
        p.rootRotationZ = cos(t + PI) * 0.01

        p.cape.rot.x = sin(t * 2) * 0.1 + PI * 0.3
    }
}
