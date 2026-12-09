import SceneKit
import UIKit

/// Personaje humanoide hecho con primitivas, con animación de correr, saltar y rodar.
final class RunnerNode: SCNNode {
    let rig = SCNNode()
    private let leftArm = SCNNode()
    private let rightArm = SCNNode()
    private let leftLeg = SCNNode()
    private let rightLeg = SCNNode()
    private var phase: Float = 0
    private var slideBlend: Float = 0
    private(set) var isCrashed = false

    init(shirt: UIColor, pants: UIColor, cap: UIColor? = nil) {
        super.init()
        addChildNode(rig)

        let skin = Mat.pbr(UIColor(red: 0.86, green: 0.64, blue: 0.5, alpha: 1), roughness: 0.55)
        let shirtM = Mat.pbr(shirt, roughness: 0.85)
        let pantsM = Mat.pbr(pants, roughness: 0.9)
        let shoeM = Mat.pbr(UIColor(white: 0.95, alpha: 1), roughness: 0.5)
        let soleM = Mat.pbr(UIColor(white: 0.1, alpha: 1), roughness: 0.7)
        let hairM = Mat.pbr(UIColor(red: 0.12, green: 0.08, blue: 0.06, alpha: 1), roughness: 0.9)
        let packM = Mat.pbr(UIColor(red: 0.18, green: 0.24, blue: 0.2, alpha: 1), roughness: 0.8)

        let torso = SCNNode(geometry: Self.box(0.5, 0.66, 0.3, 0.12, shirtM))
        torso.position = SCNVector3(0, 1.17, 0)
        rig.addChildNode(torso)

        let hips = SCNNode(geometry: Self.box(0.46, 0.24, 0.28, 0.1, pantsM))
        hips.position = SCNVector3(0, 0.84, 0)
        rig.addChildNode(hips)

        let neck = SCNNode(geometry: Self.cylinder(0.07, 0.14, skin))
        neck.position = SCNVector3(0, 1.54, 0)
        rig.addChildNode(neck)

        let headGeo = SCNSphere(radius: 0.19)
        headGeo.segmentCount = 32
        headGeo.materials = [skin]
        let head = SCNNode(geometry: headGeo)
        head.position = SCNVector3(0, 1.74, 0)
        head.scale = SCNVector3(0.95, 1.05, 1)
        rig.addChildNode(head)

        let hairGeo = SCNSphere(radius: 0.2)
        hairGeo.materials = [hairM]
        let hair = SCNNode(geometry: hairGeo)
        hair.position = SCNVector3(0, 1.8, 0.03)
        hair.scale = SCNVector3(1, 0.75, 1)
        rig.addChildNode(hair)

        if let cap = cap {
            let capM = Mat.pbr(cap, roughness: 0.7)
            let top = SCNNode(geometry: Self.cylinder(0.205, 0.1, capM))
            top.position = SCNVector3(0, 1.88, 0.01)
            rig.addChildNode(top)
            let visor = SCNNode(geometry: Self.box(0.3, 0.03, 0.2, 0.01, capM))
            visor.position = SCNVector3(0, 1.85, 0.2) // gorra hacia atrás
            rig.addChildNode(visor)
        }

        let pack = SCNNode(geometry: Self.box(0.38, 0.44, 0.18, 0.07, packM))
        pack.position = SCNVector3(0, 1.2, 0.23)
        rig.addChildNode(pack)

        limb(leftArm, at: SCNVector3(-0.33, 1.44, 0), upper: shirtM, lower: skin, length: 0.64, radius: 0.075, shoe: nil)
        limb(rightArm, at: SCNVector3(0.33, 1.44, 0), upper: shirtM, lower: skin, length: 0.64, radius: 0.075, shoe: nil)
        limb(leftLeg, at: SCNVector3(-0.12, 0.8, 0), upper: pantsM, lower: pantsM, length: 0.76, radius: 0.1, shoe: (shoeM, soleM))
        limb(rightLeg, at: SCNVector3(0.12, 0.8, 0), upper: pantsM, lower: pantsM, length: 0.76, radius: 0.1, shoe: (shoeM, soleM))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    private func limb(_ pivot: SCNNode, at p: SCNVector3, upper: SCNMaterial, lower: SCNMaterial,
                      length: CGFloat, radius: CGFloat, shoe: (SCNMaterial, SCNMaterial)?) {
        pivot.position = p
        rig.addChildNode(pivot)
        let half = length / 2
        let up = SCNNode(geometry: Self.capsule(radius, half + radius, upper))
        up.position = SCNVector3(0, Float(-half / 2), 0)
        pivot.addChildNode(up)
        let lo = SCNNode(geometry: Self.capsule(radius * 0.9, half + radius, lower))
        lo.position = SCNVector3(0, Float(-half * 1.5), 0)
        pivot.addChildNode(lo)
        if let shoe = shoe {
            let s = SCNNode(geometry: Self.box(0.17, 0.12, 0.3, 0.05, shoe.0))
            s.position = SCNVector3(0, Float(-length), -0.06)
            pivot.addChildNode(s)
            let sole = SCNNode(geometry: Self.box(0.18, 0.04, 0.31, 0.01, shoe.1))
            sole.position = SCNVector3(0, Float(-length) - 0.06, -0.06)
            pivot.addChildNode(sole)
        } else {
            let handGeo = SCNSphere(radius: radius * 1.1)
            handGeo.materials = [lower]
            let hand = SCNNode(geometry: handGeo)
            hand.position = SCNVector3(0, Float(-length), 0)
            pivot.addChildNode(hand)
        }
    }

    func animate(dt: Float, runSpeed: Float, airborne: Bool, sliding: Bool) {
        if isCrashed { return }
        let running = runSpeed > 0.1
        phase += dt * (running ? 5 + runSpeed * 0.42 : 2)
        let target: Float = sliding ? 1 : 0
        slideBlend += (target - slideBlend) * min(1, dt * 16)
        let b = slideBlend
        let amp: Float = running ? 0.95 : 0.12
        let s = sin(phase) * amp

        var ll: Float, rl: Float, la: Float, ra: Float
        if airborne && !sliding {
            ll = 1.2; rl = -0.6; la = 2.4; ra = 1.9
            rig.position.y = 0
        } else {
            ll = s; rl = -s; la = -s * 0.9; ra = s * 0.9
            rig.position.y = running ? abs(sin(phase)) * 0.07 * (1 - b) : 0
        }
        ll = ll * (1 - b) + 0.15 * b
        rl = rl * (1 - b) + 0.25 * b
        la = la * (1 - b) + 2.6 * b
        ra = ra * (1 - b) + 2.6 * b
        leftLeg.eulerAngles.x = ll
        rightLeg.eulerAngles.x = rl
        leftArm.eulerAngles = SCNVector3(la, 0, airborne ? -0.3 : 0)
        rightArm.eulerAngles = SCNVector3(ra, 0, airborne ? 0.3 : 0)
        rig.eulerAngles.x = (running ? -0.1 : 0) * (1 - b) + 1.25 * b
    }

    func crash() {
        isCrashed = true
        rig.runAction(.rotateTo(x: 1.45, y: 0.4, z: 0.2, duration: 0.25))
        leftArm.eulerAngles = SCNVector3(2.6, 0, -0.6)
        rightArm.eulerAngles = SCNVector3(2.6, 0, 0.6)
    }

    func reset() {
        isCrashed = false
        rig.removeAllActions()
        rig.eulerAngles = SCNVector3Zero
        rig.position = SCNVector3Zero
        slideBlend = 0
    }

    // MARK: helpers de geometría
    static func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ c: CGFloat, _ m: SCNMaterial) -> SCNBox {
        let g = SCNBox(width: w, height: h, length: l, chamferRadius: c)
        g.materials = [m]
        return g
    }
    static func capsule(_ r: CGFloat, _ h: CGFloat, _ m: SCNMaterial) -> SCNCapsule {
        let g = SCNCapsule(capRadius: r, height: max(h, r * 2))
        g.materials = [m]
        return g
    }
    static func cylinder(_ r: CGFloat, _ h: CGFloat, _ m: SCNMaterial) -> SCNCylinder {
        let g = SCNCylinder(radius: r, height: h)
        g.materials = [m]
        return g
    }
}
