import SceneKit
import UIKit

/// Personaje humanoide con apariencia configurable (personaje, atuendo, mochila y efecto).
final class RunnerNode: SCNNode {
    let rig = SCNNode()
    private let leftArm = SCNNode()
    private let rightArm = SCNNode()
    private let leftLeg = SCNNode()
    private let rightLeg = SCNNode()
    private let effectNode = SCNNode()
    private var trail: SCNParticleSystem?
    private var trailRate: CGFloat = 0
    private var trailOn = true
    private var phase: Float = 0
    private var slideBlend: Float = 0
    private(set) var isCrashed = false
    private(set) var look = Look()

    init(look: Look) {
        super.init()
        addChildNode(rig)
        effectNode.position = SCNVector3(0, 0.35, 0.2)
        addChildNode(effectNode)
        apply(look)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

    // MARK: - Construcción
    func apply(_ newLook: Look) {
        look = newLook
        rig.childNodes.forEach { $0.removeFromParentNode() }
        for p in [leftArm, rightArm, leftLeg, rightLeg] { p.childNodes.forEach { $0.removeFromParentNode() } }
        effectNode.removeAllParticleSystems()
        trail = nil

        let ch = Catalog.characters[look.character] ?? Catalog.characters["c_alex"]!
        let of = Catalog.outfits[look.outfit] ?? Catalog.outfits["o_urbano"]!

        let skin = ch.metallic ? Mat.pbr(ch.skin, roughness: 0.25, metalness: 1) : Mat.pbr(ch.skin, roughness: 0.55)
        let shirtM = Mat.pbr(of.shirt, roughness: of.metal > 0 ? 0.3 : 0.85, metalness: of.metal)
        if let g = of.glow { shirtM.emission.contents = g }
        let pantsM = Mat.pbr(of.pants, roughness: 0.9)
        if of.glow != nil { pantsM.emission.contents = of.pants.withAlphaComponent(1).blend(0.25) }
        let shoeM = Mat.pbr(of.shoes, roughness: 0.45, metalness: of.metal * 0.8)
        if of.glow != nil { shoeM.emission.contents = of.shoes.blend(0.35) }
        let soleM = Mat.pbr(UIColor(white: 0.1, alpha: 1), roughness: 0.7)
        let hairM = Mat.pbr(ch.hair, roughness: 0.9)

        let torso = SCNNode(geometry: Self.box(0.5, 0.66, 0.3, 0.12, shirtM))
        torso.position = SCNVector3(0, 1.17, 0)
        torso.scale = SCNVector3(ch.build, 1, ch.build)
        rig.addChildNode(torso)

        let hips = SCNNode(geometry: Self.box(0.46, 0.24, 0.28, 0.1, pantsM))
        hips.position = SCNVector3(0, 0.84, 0)
        hips.scale = SCNVector3(ch.build, 1, 1)
        rig.addChildNode(hips)

        let neck = SCNNode(geometry: Self.cylinder(0.07, 0.14, skin))
        neck.position = SCNVector3(0, 1.54, 0)
        rig.addChildNode(neck)

        let head = SCNNode(geometry: Self.sphere(0.19, skin))
        head.position = SCNVector3(0, 1.74, 0)
        head.scale = SCNVector3(0.95, 1.05, 1)
        rig.addChildNode(head)

        // Ojos (el frente del personaje mira hacia -z)
        let eyeM: SCNMaterial
        if let glow = ch.eyeGlow {
            eyeM = Mat.pbr(glow, roughness: 0.2)
            eyeM.emission.contents = glow
        } else {
            eyeM = Mat.pbr(UIColor(white: 0.05, alpha: 1), roughness: 0.2)
        }
        for ex: Float in [-0.07, 0.07] {
            let eye = SCNNode(geometry: Self.sphere(ch.eyeGlow != nil ? 0.035 : 0.026, eyeM))
            eye.position = SCNVector3(ex, 1.77, -0.165)
            rig.addChildNode(eye)
        }
        if ch.metallic {
            let antenna = SCNNode(geometry: Self.cylinder(0.012, 0.22, skin))
            antenna.position = SCNVector3(0.1, 2.0, 0)
            rig.addChildNode(antenna)
            let tip = SCNNode(geometry: Self.sphere(0.04, eyeM))
            tip.position = SCNVector3(0.1, 2.12, 0)
            rig.addChildNode(tip)
        }

        buildHair(ch, hairM)
        buildHat(of)
        buildBackpack(Catalog.backpacks[look.backpack] ?? .none, accent: of.hatColor)

        limb(leftArm, at: SCNVector3(-0.33 * ch.build, 1.44, 0), upper: shirtM, lower: skin, length: 0.64, radius: 0.075, shoe: nil)
        limb(rightArm, at: SCNVector3(0.33 * ch.build, 1.44, 0), upper: shirtM, lower: skin, length: 0.64, radius: 0.075, shoe: nil)
        limb(leftLeg, at: SCNVector3(-0.12, 0.8, 0), upper: pantsM, lower: pantsM, length: 0.76, radius: 0.1, shoe: (shoeM, soleM))
        limb(rightLeg, at: SCNVector3(0.12, 0.8, 0), upper: pantsM, lower: pantsM, length: 0.76, radius: 0.1, shoe: (shoeM, soleM))

        if let ps = Self.makeEffect(Catalog.effects[look.effect] ?? .none) {
            trail = ps
            trailRate = ps.birthRate
            ps.birthRate = trailOn ? trailRate : 0
            effectNode.addParticleSystem(ps)
        }
    }

    private func buildHair(_ ch: CharacterDef, _ m: SCNMaterial) {
        switch ch.hairStyle {
        case .bald:
            break
        case .short, .ponytail, .spiky:
            let hair = SCNNode(geometry: Self.sphere(0.2, m))
            hair.position = SCNVector3(0, 1.8, 0.03)
            hair.scale = SCNVector3(1, 0.75, 1)
            rig.addChildNode(hair)
            if ch.hairStyle == .ponytail {
                let tail = SCNNode(geometry: Self.capsule(0.07, 0.36, m))
                tail.position = SCNVector3(0, 1.66, 0.24)
                tail.eulerAngles.x = 0.5
                rig.addChildNode(tail)
            }
            if ch.hairStyle == .spiky {
                for i in 0..<5 {
                    let cone = SCNCone(topRadius: 0, bottomRadius: 0.06, height: 0.2)
                    cone.materials = [m]
                    let n = SCNNode(geometry: cone)
                    let z = -0.12 + Float(i) * 0.07
                    n.position = SCNVector3(0, 1.95 - abs(z) * 0.4, z)
                    n.eulerAngles.x = z * 1.5
                    rig.addChildNode(n)
                }
            }
        case .afro:
            let hair = SCNNode(geometry: Self.sphere(0.27, m))
            hair.position = SCNVector3(0, 1.86, 0.05)
            rig.addChildNode(hair)
        }
    }

    private func buildHat(_ of: OutfitDef) {
        let m = Mat.pbr(of.hatColor, roughness: of.hat == .crown ? 0.25 : 0.7, metalness: of.hat == .crown ? 1 : 0)
        switch of.hat {
        case .none:
            break
        case .cap:
            let top = SCNNode(geometry: Self.cylinder(0.205, 0.1, m))
            top.position = SCNVector3(0, 1.88, 0.01)
            rig.addChildNode(top)
            let visor = SCNNode(geometry: Self.box(0.3, 0.03, 0.2, 0.01, m))
            visor.position = SCNVector3(0, 1.85, 0.2) // gorra hacia atrás
            rig.addChildNode(visor)
        case .beanie:
            let b = SCNNode(geometry: Self.sphere(0.215, m))
            b.position = SCNVector3(0, 1.82, 0.02)
            b.scale = SCNVector3(1, 0.85, 1)
            rig.addChildNode(b)
            let pom = SCNNode(geometry: Self.sphere(0.07, Mat.pbr(UIColor.white, roughness: 0.9)))
            pom.position = SCNVector3(0, 2.02, 0.02)
            rig.addChildNode(pom)
        case .crown:
            let ring = SCNNode(geometry: Self.cylinder(0.16, 0.1, m))
            ring.position = SCNVector3(0, 1.98, 0.02)
            rig.addChildNode(ring)
            for i in 0..<6 {
                let a = Float(i) / 6 * .pi * 2
                let cone = SCNCone(topRadius: 0, bottomRadius: 0.04, height: 0.1)
                cone.materials = [m]
                let n = SCNNode(geometry: cone)
                n.position = SCNVector3(cos(a) * 0.13, 2.08, 0.02 + sin(a) * 0.13)
                rig.addChildNode(n)
            }
            let gem = Mat.pbr(UIColor.red, roughness: 0.1)
            gem.emission.contents = UIColor(red: 0.5, green: 0, blue: 0, alpha: 1)
            let g = SCNNode(geometry: Self.sphere(0.03, gem))
            g.position = SCNVector3(0, 1.98, -0.16)
            rig.addChildNode(g)
        case .headphones:
            let band = SCNTorus(ringRadius: 0.215, pipeRadius: 0.022)
            band.materials = [m]
            let bn = SCNNode(geometry: band)
            bn.position = SCNVector3(0, 1.76, 0)
            bn.eulerAngles.x = .pi / 2
            bn.eulerAngles.z = .pi / 2
            rig.addChildNode(bn)
            let cupM = Mat.pbr(UIColor(red: 0.9, green: 0.2, blue: 0.9, alpha: 1), roughness: 0.4)
            cupM.emission.contents = UIColor(red: 0.3, green: 0, blue: 0.3, alpha: 1)
            for sx: Float in [-1, 1] {
                let cup = SCNNode(geometry: Self.cylinder(0.08, 0.07, cupM))
                cup.position = SCNVector3(sx * 0.2, 1.74, 0)
                cup.eulerAngles.z = .pi / 2
                rig.addChildNode(cup)
            }
        case .headband:
            let b = SCNNode(geometry: Self.cylinder(0.198, 0.06, m))
            b.position = SCNVector3(0, 1.82, 0.02)
            rig.addChildNode(b)
            let tail = SCNNode(geometry: Self.box(0.05, 0.25, 0.02, 0, m))
            tail.position = SCNVector3(0.05, 1.72, 0.23)
            tail.eulerAngles.z = 0.3
            rig.addChildNode(tail)
        }
    }

    private func buildBackpack(_ style: BackpackStyle, accent: UIColor) {
        let holder = SCNNode()
        holder.position = SCNVector3(0, 1.2, 0.22)
        let dark = Mat.pbr(UIColor(white: 0.12, alpha: 1), roughness: 0.6, metalness: 0.4)
        switch style {
        case .none:
            return
        case .classic:
            let m = Mat.pbr(UIColor(red: 0.18, green: 0.24, blue: 0.2, alpha: 1), roughness: 0.8)
            holder.addChildNode(SCNNode(geometry: Self.box(0.38, 0.44, 0.18, 0.07, m)))
            let flap = SCNNode(geometry: Self.box(0.36, 0.14, 0.2, 0.05, Mat.pbr(accent, roughness: 0.7)))
            flap.position = SCNVector3(0, 0.16, 0.01)
            holder.addChildNode(flap)
        case .school:
            let m = Mat.pbr(UIColor(red: 0.95, green: 0.75, blue: 0.1, alpha: 1), roughness: 0.7)
            holder.addChildNode(SCNNode(geometry: Self.box(0.42, 0.5, 0.22, 0.1, m)))
            let pocket = SCNNode(geometry: Self.box(0.3, 0.2, 0.08, 0.05, Mat.pbr(UIColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1), roughness: 0.7)))
            pocket.position = SCNVector3(0, -0.1, 0.12)
            holder.addChildNode(pocket)
        case .skateboard:
            let deck = SCNNode(geometry: Self.box(0.24, 0.85, 0.04, 0.1, Mat.pbr(UIColor(red: 0.9, green: 0.25, blue: 0.2, alpha: 1), roughness: 0.6)))
            deck.eulerAngles.z = 0.35
            deck.position = SCNVector3(0, 0, 0.06)
            for wy: Float in [-0.3, 0.3] {
                for wx: Float in [-0.09, 0.09] {
                    let w = SCNNode(geometry: Self.cylinder(0.04, 0.04, Mat.pbr(UIColor.white, roughness: 0.4)))
                    w.eulerAngles.x = .pi / 2
                    w.position = SCNVector3(wx, wy, 0.05)
                    deck.addChildNode(w)
                }
            }
            holder.addChildNode(deck)
        case .guitar:
            let wood = Mat.pbr(UIColor(red: 0.75, green: 0.4, blue: 0.15, alpha: 1), roughness: 0.4)
            let g = SCNNode()
            let body1 = SCNNode(geometry: Self.sphere(0.2, wood)); body1.scale = SCNVector3(1, 1, 0.35)
            body1.position = SCNVector3(0, -0.15, 0)
            let body2 = SCNNode(geometry: Self.sphere(0.15, wood)); body2.scale = SCNVector3(1, 1, 0.35)
            body2.position = SCNVector3(0, 0.1, 0)
            let neck = SCNNode(geometry: Self.box(0.06, 0.6, 0.04, 0.01, dark))
            neck.position = SCNVector3(0, 0.5, 0)
            [body1, body2, neck].forEach { g.addChildNode($0) }
            g.eulerAngles.z = -0.5
            g.position = SCNVector3(0, -0.05, 0.08)
            holder.addChildNode(g)
        case .jetpack:
            let metal = Mat.pbr(UIColor(white: 0.8, alpha: 1), roughness: 0.25, metalness: 1)
            for sx: Float in [-0.11, 0.11] {
                let tank = SCNNode(geometry: Self.capsule(0.1, 0.55, metal))
                tank.position = SCNVector3(sx, 0, 0.02)
                holder.addChildNode(tank)
                let nozzle = SCNNode(geometry: SCNCone(topRadius: 0.05, bottomRadius: 0.08, height: 0.1))
                nozzle.geometry?.materials = [dark]
                nozzle.position = SCNVector3(sx, -0.32, 0.02)
                holder.addChildNode(nozzle)
                if let flame = Self.makeEffect(.fire) {
                    flame.birthRate = 80
                    flame.particleSize = 0.12
                    flame.emitterShape = SCNSphere(radius: 0.03)
                    flame.emittingDirection = SCNVector3(0, -1, 0)
                    flame.particleVelocity = 1.5
                    let fn = SCNNode()
                    fn.position = SCNVector3(sx, -0.38, 0.02)
                    fn.addParticleSystem(flame)
                    holder.addChildNode(fn)
                }
            }
        case .wings:
            let feather = Mat.pbr(UIColor(white: 0.97, alpha: 1), roughness: 0.6)
            feather.emission.contents = UIColor(red: 0.25, green: 0.25, blue: 0.3, alpha: 1)
            for sx: Float in [-1, 1] {
                let pivot = SCNNode()
                pivot.position = SCNVector3(sx * 0.08, 0.1, 0.02)
                for i in 0..<3 {
                    let f = SCNNode(geometry: Self.box(0.6 - CGFloat(i) * 0.12, 0.14, 0.03, 0.06, feather))
                    f.position = SCNVector3(sx * (0.3 - Float(i) * 0.04), 0.12 - Float(i) * 0.14, 0)
                    f.eulerAngles.z = sx * (0.5 - Float(i) * 0.2)
                    pivot.addChildNode(f)
                }
                pivot.eulerAngles.y = sx * 0.35
                let flap = SCNAction.sequence([
                    .rotateBy(x: 0, y: CGFloat(sx) * 0.35, z: 0, duration: 0.45),
                    .rotateBy(x: 0, y: CGFloat(-sx) * 0.35, z: 0, duration: 0.45)
                ])
                pivot.runAction(.repeatForever(flap))
                holder.addChildNode(pivot)
            }
        }
        rig.addChildNode(holder)
    }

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
            let hand = SCNNode(geometry: Self.sphere(radius * 1.1, lower))
            hand.position = SCNVector3(0, Float(-length), 0)
            pivot.addChildNode(hand)
        }
    }

    // MARK: - Efectos
    func setTrail(_ on: Bool) {
        guard on != trailOn else { return }
        trailOn = on
        trail?.birthRate = on ? trailRate : 0
    }

    static func makeEffect(_ style: EffectStyle) -> SCNParticleSystem? {
        if style == .none { return nil }
        let ps = SCNParticleSystem()
        ps.particleImage = Tex.softDot
        ps.birthRate = 70
        ps.particleLifeSpan = 0.6
        ps.particleLifeSpanVariation = 0.2
        ps.particleSize = 0.12
        ps.particleSizeVariation = 0.05
        ps.emitterShape = SCNSphere(radius: 0.25)
        ps.birthLocation = .volume
        ps.particleVelocity = 0.8
        ps.particleVelocityVariation = 0.4
        ps.emittingDirection = SCNVector3(0, 1, 0)
        ps.spreadingAngle = 50
        ps.blendMode = .additive
        ps.isLightingEnabled = false
        ps.isAffectedByGravity = false
        switch style {
        case .none:
            return nil
        case .dust:
            ps.blendMode = .alpha
            ps.particleColor = UIColor(red: 0.75, green: 0.68, blue: 0.58, alpha: 0.6)
            ps.particleSize = 0.28
            ps.particleLifeSpan = 0.8
            ps.particleVelocity = 0.4
            ps.birthRate = 40
            ps.emitterShape = SCNSphere(radius: 0.2)
            ps.particleColorVariation = SCNVector4(0, 0, 0.15, 0.2)
        case .sparks:
            ps.particleColor = UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
            ps.particleSize = 0.05
            ps.particleVelocity = 3
            ps.spreadingAngle = 70
            ps.acceleration = SCNVector3(0, -6, 0)
            ps.particleLifeSpan = 0.5
            ps.birthRate = 120
        case .stars:
            ps.particleImage = Tex.star
            ps.particleColor = UIColor(red: 1, green: 0.95, blue: 0.6, alpha: 1)
            ps.particleColorVariation = SCNVector4(0.15, 0.3, 0, 0)
            ps.particleSize = 0.14
            ps.particleAngularVelocity = 180
            ps.particleAngularVelocityVariation = 90
            ps.particleLifeSpan = 1.0
            ps.birthRate = 30
        case .fire:
            ps.particleColor = UIColor.orange
            ps.particleSize = 0.3
            ps.particleVelocity = 1.4
            ps.spreadingAngle = 25
            ps.particleLifeSpan = 0.5
            ps.birthRate = 140
            let anim = CAKeyframeAnimation()
            anim.values = [UIColor(red: 1, green: 0.95, blue: 0.5, alpha: 1), UIColor(red: 1, green: 0.45, blue: 0.05, alpha: 1),
                           UIColor(red: 0.6, green: 0.05, blue: 0, alpha: 0)]
            anim.keyTimes = [0, 0.4, 1]
            anim.duration = 1
            let sizeAnim = CAKeyframeAnimation()
            sizeAnim.values = [0.32, 0.22, 0.05]
            sizeAnim.keyTimes = [0, 0.5, 1]
            sizeAnim.duration = 1
            ps.propertyControllers = [
                .color: SCNParticlePropertyController(animation: anim),
                .size: SCNParticlePropertyController(animation: sizeAnim)
            ]
        case .rainbow:
            ps.particleColor = UIColor(red: 1, green: 0.2, blue: 0.2, alpha: 1)
            ps.particleColorVariation = SCNVector4(1, 0, 0, 0)
            ps.particleSize = 0.2
            ps.particleLifeSpan = 1.0
            ps.particleVelocity = 0.3
            ps.birthRate = 110
        case .lightning:
            ps.particleColor = UIColor(red: 0.4, green: 0.9, blue: 1, alpha: 1)
            ps.particleColorVariation = SCNVector4(0.05, 0.2, 0, 0)
            ps.particleSize = 0.06
            ps.particleVelocity = 4
            ps.spreadingAngle = 180
            ps.particleLifeSpan = 0.18
            ps.birthRate = 260
            ps.emitterShape = SCNSphere(radius: 0.5)
        }
        return ps
    }

    func celebrate() {
        rig.runAction(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 0.6))
        let ps = SCNParticleSystem()
        ps.particleImage = Tex.star
        ps.birthRate = 400
        ps.emissionDuration = 0.15
        ps.loops = false
        ps.particleLifeSpan = 1.2
        ps.particleSize = 0.1
        ps.particleVelocity = 4
        ps.particleVelocityVariation = 2
        ps.spreadingAngle = 60
        ps.emittingDirection = SCNVector3(0, 1, 0)
        ps.acceleration = SCNVector3(0, -6, 0)
        ps.particleColor = UIColor(red: 1, green: 0.8, blue: 0.2, alpha: 1)
        ps.particleColorVariation = SCNVector4(1, 0.3, 0, 0)
        ps.particleAngularVelocity = 300
        ps.blendMode = .additive
        ps.isLightingEnabled = false
        let n = SCNNode()
        n.position = SCNVector3(0, 1.0, 0)
        n.addParticleSystem(ps)
        addChildNode(n)
        n.runAction(.sequence([.wait(duration: 2), .removeFromParentNode()]))
    }

    // MARK: - Animación
    func animate(dt: Float, runSpeed: Float, airborne: Bool, sliding: Bool) {
        if isCrashed { return }
        let running = runSpeed > 0.1
        phase += dt * (running ? 5 + runSpeed * 0.42 : 2)
        let target: Float = sliding ? 1 : 0
        slideBlend += (target - slideBlend) * min(1, dt * 16)
        let b = slideBlend
        let amp: Float = running ? 0.95 : 0.08
        let s = sin(phase) * amp

        var ll: Float, rl: Float, la: Float, ra: Float
        if airborne && !sliding {
            ll = 1.2; rl = -0.6; la = 2.4; ra = 1.9
            rig.position.y = 0
        } else {
            ll = s; rl = -s; la = -s * 0.9; ra = s * 0.9
            if !running { la -= 0.05; ra += 0.05 }
            rig.position.y = running ? abs(sin(phase)) * 0.07 * (1 - b) : sin(phase * 1.3) * 0.01
        }
        ll = ll * (1 - b) + 0.15 * b
        rl = rl * (1 - b) + 0.25 * b
        la = la * (1 - b) + 2.6 * b
        ra = ra * (1 - b) + 2.6 * b
        leftLeg.eulerAngles.x = ll
        rightLeg.eulerAngles.x = rl
        leftArm.eulerAngles = SCNVector3(la, 0, airborne ? -0.3 : (running ? 0 : -0.08))
        rightArm.eulerAngles = SCNVector3(ra, 0, airborne ? 0.3 : (running ? 0 : 0.08))
        rig.eulerAngles.x = (running ? -0.1 : 0) * (1 - b) + 1.25 * b
    }

    func crash() {
        isCrashed = true
        setTrail(false)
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

    // MARK: - Helpers de geometría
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
    static func sphere(_ r: CGFloat, _ m: SCNMaterial) -> SCNSphere {
        let g = SCNSphere(radius: r)
        g.segmentCount = 32
        g.materials = [m]
        return g
    }
}

extension UIColor {
    /// Versión más oscura del color (para brillo/emisión suave).
    func blend(_ f: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: r * f, green: g * f, blue: b * f, alpha: 1)
    }
}
