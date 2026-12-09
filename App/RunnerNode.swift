import SceneKit
import UIKit

/// Personaje humanoide detallado con apariencia configurable
/// (personaje, atuendo, mochila y efecto). Tiene rodillas, codos, manos,
/// cara con ojos/cejas/nariz/boca/orejas y ropa con textura de tela.
final class RunnerNode: SCNNode {
    let rig = SCNNode()
    private let upper = SCNNode()        // torso, cabeza y brazos (gira al correr)
    private let leftArm = SCNNode()
    private let rightArm = SCNNode()
    private let leftElbow = SCNNode()
    private let rightElbow = SCNNode()
    private let leftLeg = SCNNode()
    private let rightLeg = SCNNode()
    private let leftKnee = SCNNode()
    private let rightKnee = SCNNode()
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

    // MARK: - Texturas de tela
    private static let fabricTex: UIImage = Tex.image(CGSize(width: 128, height: 128)) { c, s in
        c.setFillColor(UIColor(white: 0.95, alpha: 1).cgColor)
        c.fill(CGRect(origin: .zero, size: s))
        c.setFillColor(UIColor(white: 0.84, alpha: 1).cgColor)
        var i: CGFloat = 0
        while i < s.width {
            c.fill(CGRect(x: i, y: 0, width: 1, height: s.height))
            c.fill(CGRect(x: 0, y: i + 2, width: s.width, height: 1))
            i += 4
        }
        Tex.noise(c, s, count: 700, range: 0.75...1.0, alpha: 0.45, maxSize: 2)
    }

    private static let denimTex: UIImage = Tex.image(CGSize(width: 128, height: 128)) { c, s in
        c.setFillColor(UIColor(white: 0.9, alpha: 1).cgColor)
        c.fill(CGRect(origin: .zero, size: s))
        c.setStrokeColor(UIColor(white: 0.72, alpha: 1).cgColor)
        c.setLineWidth(1)
        var x: CGFloat = -s.height
        while x < s.width {
            c.move(to: CGPoint(x: x, y: s.height))
            c.addLine(to: CGPoint(x: x + s.height, y: 0))
            x += 3
        }
        c.strokePath()
        Tex.noise(c, s, count: 900, range: 0.7...1.0, alpha: 0.5, maxSize: 2)
    }

    private static func cloth(_ color: UIColor, tex: UIImage, roughness: CGFloat = 0.85, metal: CGFloat = 0) -> SCNMaterial {
        let m = Mat.pbr(color, roughness: roughness, metalness: metal)
        m.multiply.contents = tex
        m.multiply.wrapS = .repeat
        m.multiply.wrapT = .repeat
        m.multiply.contentsTransform = SCNMatrix4MakeScale(3, 3, 1)
        return m
    }

    // MARK: - Construcción
    func apply(_ newLook: Look) {
        look = newLook
        rig.childNodes.forEach { $0.removeFromParentNode() }
        upper.childNodes.forEach { $0.removeFromParentNode() }
        for p in [leftArm, rightArm, leftElbow, rightElbow, leftLeg, rightLeg, leftKnee, rightKnee] {
            p.childNodes.forEach { $0.removeFromParentNode() }
            p.eulerAngles = SCNVector3Zero
        }
        effectNode.removeAllParticleSystems()
        trail = nil
        rig.addChildNode(upper)

        let ch = Catalog.characters[look.character] ?? Catalog.characters["c_alex"]!
        let of = Catalog.outfits[look.outfit] ?? Catalog.outfits["o_urbano"]!
        let isRobot = ch.metallic
        let female = look.character == "c_mia" || look.character == "c_zoe"
        let b = ch.build

        // Materiales
        let skin = isRobot ? Mat.pbr(ch.skin, roughness: 0.25, metalness: 1) : Mat.pbr(ch.skin, roughness: 0.5)
        let shirtM = Self.cloth(of.shirt, tex: Self.fabricTex, roughness: of.metal > 0 ? 0.35 : 0.85, metal: of.metal)
        if let g = of.glow { shirtM.emission.contents = g }
        let pantsM = Self.cloth(of.pants, tex: Self.denimTex, roughness: 0.9)
        if of.glow != nil { pantsM.emission.contents = of.pants.blend(0.25) }
        let shoeM = Mat.pbr(of.shoes, roughness: 0.4, metalness: of.metal * 0.8)
        if of.glow != nil { shoeM.emission.contents = of.shoes.blend(0.35) }
        let soleM = Mat.pbr(UIColor(white: 0.95, alpha: 1), roughness: 0.6)
        let accentM = Mat.pbr(of.hatColor, roughness: 0.5)
        let darkM = Mat.pbr(UIColor(white: 0.08, alpha: 1), roughness: 0.5)
        let metalM = Mat.pbr(UIColor(white: 0.85, alpha: 1), roughness: 0.2, metalness: 1)
        let hairM = Mat.pbr(ch.hair, roughness: 0.6)

        // --- Cadera y cinturón (fijos al rig) ---
        let hips = SCNNode(geometry: Self.box(0.44, 0.22, 0.27, 0.1, pantsM))
        hips.position = SCNVector3(0, 0.84, 0)
        hips.scale = SCNVector3(b, 1, 1)
        rig.addChildNode(hips)
        let belt = SCNNode(geometry: Self.box(0.46, 0.06, 0.285, 0.03, darkM))
        belt.position = SCNVector3(0, 0.94, 0)
        belt.scale = SCNVector3(b, 1, 1)
        rig.addChildNode(belt)
        let buckle = SCNNode(geometry: Self.box(0.07, 0.05, 0.02, 0.01, metalM))
        buckle.position = SCNVector3(0, 0.94, -0.145)
        rig.addChildNode(buckle)

        // --- Torso (cintura + pecho + hombros) ---
        let waist = SCNNode(geometry: Self.box(0.42, 0.24, 0.26, 0.1, shirtM))
        waist.position = SCNVector3(0, 1.06, 0)
        waist.scale = SCNVector3(b, 1, b)
        upper.addChildNode(waist)
        let chest = SCNNode(geometry: Self.box(0.52, 0.36, 0.3, 0.13, shirtM))
        chest.position = SCNVector3(0, 1.28, 0)
        chest.scale = SCNVector3(b, 1, b)
        upper.addChildNode(chest)
        for sx: Float in [-1, 1] {
            let sh = SCNNode(geometry: Self.sphere(0.1, shirtM))
            sh.position = SCNVector3(sx * 0.25 * b, 1.4, 0)
            upper.addChildNode(sh)
        }
        // Dobladillo de la playera
        let hem = SCNNode(geometry: Self.box(0.44, 0.04, 0.275, 0.02, shirtM))
        hem.position = SCNVector3(0, 0.97, 0)
        hem.scale = SCNVector3(b, 1, b)
        upper.addChildNode(hem)
        // Cuello de la playera
        let collar = SCNNode(geometry: SCNTorus(ringRadius: 0.085, pipeRadius: 0.022))
        collar.geometry?.materials = [isRobot ? metalM : accentM]
        collar.position = SCNVector3(0, 1.46, 0)
        upper.addChildNode(collar)
        // Logo en el pecho
        let logo = SCNNode(geometry: Self.box(0.16, 0.1, 0.01, 0.02, accentM))
        logo.position = SCNVector3(0.08 * b, 1.3, -0.152 * b)
        upper.addChildNode(logo)
        let logoDot = SCNNode(geometry: Self.box(0.06, 0.04, 0.012, 0.01, Mat.pbr(UIColor.white, roughness: 0.5)))
        logoDot.position = SCNVector3(0.08 * b, 1.3, -0.158 * b)
        upper.addChildNode(logoDot)
        if isRobot {
            let coreM = Mat.pbr(ch.eyeGlow ?? .cyan, roughness: 0.2)
            coreM.emission.contents = ch.eyeGlow ?? UIColor.cyan
            let core = SCNNode(geometry: Self.cylinder(0.05, 0.02, coreM))
            core.eulerAngles.x = .pi / 2
            core.position = SCNVector3(-0.08, 1.3, -0.155)
            upper.addChildNode(core)
        }

        // --- Cuello y cabeza ---
        let neck = SCNNode(geometry: Self.cylinder(0.065, 0.14, skin))
        neck.position = SCNVector3(0, 1.53, 0)
        upper.addChildNode(neck)
        let head = SCNNode(geometry: Self.sphere(0.19, skin))
        head.position = SCNVector3(0, 1.74, 0)
        head.scale = SCNVector3(0.93, 1.05, 0.98)
        upper.addChildNode(head)
        let jaw = SCNNode(geometry: Self.sphere(0.14, skin))
        jaw.position = SCNVector3(0, 1.67, -0.04)
        jaw.scale = SCNVector3(1, 0.8, 1)
        upper.addChildNode(jaw)

        buildFace(ch, isRobot: isRobot, female: female, skin: skin, hairM: hairM)
        buildHair(ch, hairM)
        buildHat(of)
        buildBackpack(Catalog.backpacks[look.backpack] ?? .none, accent: of.hatColor)

        // --- Brazos y piernas articulados ---
        arm(leftArm, elbow: leftElbow, side: -1, at: SCNVector3(-0.3 * b, 1.4, 0), sleeve: shirtM, skin: skin)
        arm(rightArm, elbow: rightElbow, side: 1, at: SCNVector3(0.3 * b, 1.4, 0), sleeve: shirtM, skin: skin)
        leg(leftLeg, knee: leftKnee, at: SCNVector3(-0.115, 0.8, 0), pants: pantsM, shoe: shoeM, sole: soleM, accent: accentM)
        leg(rightLeg, knee: rightKnee, at: SCNVector3(0.115, 0.8, 0), pants: pantsM, shoe: shoeM, sole: soleM, accent: accentM)

        if let ps = Self.makeEffect(Catalog.effects[look.effect] ?? .none) {
            trail = ps
            trailRate = ps.birthRate
            ps.birthRate = trailOn ? trailRate : 0
            effectNode.addParticleSystem(ps)
        }
    }

    private func buildFace(_ ch: CharacterDef, isRobot: Bool, female: Bool, skin: SCNMaterial, hairM: SCNMaterial) {
        if isRobot {
            // Visor luminoso, rejilla de boca y tornillos en lugar de orejas
            let glow = ch.eyeGlow ?? .cyan
            let visorM = Mat.pbr(UIColor(white: 0.05, alpha: 1), roughness: 0.1, metalness: 0.5)
            let visor = SCNNode(geometry: Self.box(0.26, 0.08, 0.06, 0.03, visorM))
            visor.position = SCNVector3(0, 1.775, -0.16)
            upper.addChildNode(visor)
            let eyeM = Mat.pbr(glow, roughness: 0.2)
            eyeM.emission.contents = glow
            for ex: Float in [-0.06, 0.06] {
                let e = SCNNode(geometry: Self.box(0.06, 0.025, 0.01, 0.01, eyeM))
                e.position = SCNVector3(ex, 1.775, -0.192)
                upper.addChildNode(e)
            }
            let grillM = Mat.pbr(UIColor(white: 0.2, alpha: 1), roughness: 0.4, metalness: 0.8)
            for i in 0..<3 {
                let g = SCNNode(geometry: Self.box(0.08, 0.008, 0.02, 0, grillM))
                g.position = SCNVector3(0, 1.67 - Float(i) * 0.016, -0.175)
                upper.addChildNode(g)
            }
            for sx: Float in [-1, 1] {
                let bolt = SCNNode(geometry: Self.cylinder(0.04, 0.05, grillM))
                bolt.eulerAngles.z = .pi / 2
                bolt.position = SCNVector3(sx * 0.18, 1.74, 0)
                upper.addChildNode(bolt)
            }
            let antenna = SCNNode(geometry: Self.cylinder(0.012, 0.22, skin))
            antenna.position = SCNVector3(0.1, 2.0, 0)
            upper.addChildNode(antenna)
            let tip = SCNNode(geometry: Self.sphere(0.04, eyeM))
            tip.position = SCNVector3(0.1, 2.12, 0)
            upper.addChildNode(tip)
            return
        }

        let white = Mat.pbr(UIColor(white: 0.97, alpha: 1), roughness: 0.25)
        let iris = Mat.pbr(UIColor(red: 0.22, green: 0.13, blue: 0.07, alpha: 1), roughness: 0.2)
        let shine = Mat.pbr(UIColor.white, roughness: 0.1)
        shine.emission.contents = UIColor.white
        for ex: Float in [-0.068, 0.068] {
            let e = SCNNode(geometry: Self.sphere(0.036, white))
            e.position = SCNVector3(ex, 1.775, -0.152)
            e.scale = SCNVector3(1, 1.1, 0.8)
            upper.addChildNode(e)
            let p = SCNNode(geometry: Self.sphere(0.021, iris))
            p.position = SCNVector3(ex, 1.773, -0.176)
            upper.addChildNode(p)
            let h = SCNNode(geometry: Self.sphere(0.007, shine))
            h.position = SCNVector3(ex + 0.008, 1.783, -0.195)
            upper.addChildNode(h)
            // Cejas
            let brow = SCNNode(geometry: Self.box(0.075, 0.016, 0.02, 0.006, hairM))
            brow.position = SCNVector3(ex, 1.822, -0.172)
            brow.eulerAngles.z = ex > 0 ? -0.12 : 0.12
            upper.addChildNode(brow)
            // Pestañas para personajes femeninos
            if female {
                let lash = SCNNode(geometry: Self.box(0.06, 0.01, 0.012, 0.004, Mat.pbr(UIColor.black, roughness: 0.5)))
                lash.position = SCNVector3(ex + (ex > 0 ? 0.01 : -0.01), 1.803, -0.18)
                lash.eulerAngles.z = ex > 0 ? -0.25 : 0.25
                upper.addChildNode(lash)
            }
        }
        // Nariz
        let nose = SCNNode(geometry: Self.sphere(0.03, skin))
        nose.position = SCNVector3(0, 1.728, -0.19)
        nose.scale = SCNVector3(0.8, 1.1, 1)
        upper.addChildNode(nose)
        // Boca
        let lipColor = female ? UIColor(red: 0.75, green: 0.3, blue: 0.35, alpha: 1)
                              : UIColor(red: 0.55, green: 0.28, blue: 0.25, alpha: 1)
        let mouth = SCNNode(geometry: Self.box(0.075, 0.016, 0.02, 0.008, Mat.pbr(lipColor, roughness: 0.4)))
        mouth.position = SCNVector3(0, 1.663, -0.168)
        upper.addChildNode(mouth)
        // Orejas
        for sx: Float in [-1, 1] {
            let ear = SCNNode(geometry: Self.sphere(0.05, skin))
            ear.position = SCNVector3(sx * 0.178, 1.74, 0.01)
            ear.scale = SCNVector3(0.45, 1, 0.75)
            upper.addChildNode(ear)
            if female {
                let ring = SCNNode(geometry: Self.sphere(0.014, Mat.pbr(UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1),
                                                                         roughness: 0.2, metalness: 1)))
                ring.position = SCNVector3(sx * 0.185, 1.69, 0.01)
                upper.addChildNode(ring)
            }
        }
        // Barba para Tony
        if look.character == "c_tony" {
            let beard = SCNNode(geometry: Self.sphere(0.15, hairM))
            beard.position = SCNVector3(0, 1.645, -0.05)
            beard.scale = SCNVector3(1.05, 0.75, 0.95)
            upper.addChildNode(beard)
            let stache = SCNNode(geometry: Self.box(0.12, 0.025, 0.03, 0.012, hairM))
            stache.position = SCNVector3(0, 1.69, -0.183)
            upper.addChildNode(stache)
            // la boca queda encima de la barba
            mouth.position = SCNVector3(0, 1.665, -0.19)
        }
    }

    private func buildHair(_ ch: CharacterDef, _ m: SCNMaterial) {
        switch ch.hairStyle {
        case .bald:
            break
        case .short, .ponytail, .spiky:
            let hair = SCNNode(geometry: Self.sphere(0.2, m))
            hair.position = SCNVector3(0, 1.81, 0.045)
            hair.scale = SCNVector3(1, 0.8, 1.02)
            upper.addChildNode(hair)
            let fringe = SCNNode(geometry: Self.sphere(0.12, m))
            fringe.position = SCNVector3(0.04, 1.87, -0.09)
            fringe.scale = SCNVector3(1.4, 0.45, 0.8)
            upper.addChildNode(fringe)
            for sx: Float in [-1, 1] {
                let burn = SCNNode(geometry: Self.box(0.03, 0.08, 0.06, 0.01, m))
                burn.position = SCNVector3(sx * 0.172, 1.76, -0.02)
                upper.addChildNode(burn)
            }
            if ch.hairStyle == .ponytail {
                let tie = SCNNode(geometry: SCNTorus(ringRadius: 0.05, pipeRadius: 0.015))
                tie.geometry?.materials = [Mat.pbr(UIColor(red: 0.95, green: 0.3, blue: 0.5, alpha: 1), roughness: 0.6)]
                tie.position = SCNVector3(0, 1.78, 0.21)
                tie.eulerAngles.x = .pi / 2 + 0.4
                upper.addChildNode(tie)
                let tail = SCNNode(geometry: Self.capsule(0.07, 0.4, m))
                tail.position = SCNVector3(0, 1.62, 0.26)
                tail.eulerAngles.x = 0.45
                upper.addChildNode(tail)
            }
            if ch.hairStyle == .spiky {
                for i in 0..<6 {
                    let cone = SCNCone(topRadius: 0, bottomRadius: 0.055, height: 0.2)
                    cone.materials = [m]
                    let n = SCNNode(geometry: cone)
                    let z = -0.14 + Float(i) * 0.065
                    n.position = SCNVector3(0, 1.96 - abs(z) * 0.4, z + 0.03)
                    n.eulerAngles.x = z * 1.6
                    upper.addChildNode(n)
                }
            }
        case .afro:
            let hair = SCNNode(geometry: Self.sphere(0.26, m))
            hair.position = SCNVector3(0, 1.86, 0.05)
            upper.addChildNode(hair)
            for i in 0..<10 {
                let a = Float(i) / 10 * .pi * 2
                let puff = SCNNode(geometry: Self.sphere(0.09, m))
                puff.position = SCNVector3(cos(a) * 0.22, 1.86 + sin(a * 2) * 0.06, 0.05 + sin(a) * 0.22)
                upper.addChildNode(puff)
            }
            let band = SCNNode(geometry: Self.cylinder(0.2, 0.04, Mat.pbr(UIColor(red: 0.95, green: 0.75, blue: 0.1, alpha: 1), roughness: 0.6)))
            band.position = SCNVector3(0, 1.8, 0.01)
            upper.addChildNode(band)
        }
    }

    private func buildHat(_ of: OutfitDef) {
        let m = Mat.pbr(of.hatColor, roughness: of.hat == .crown ? 0.25 : 0.7, metalness: of.hat == .crown ? 1 : 0)
        switch of.hat {
        case .none:
            break
        case .cap:
            let top = SCNNode(geometry: Self.sphere(0.21, m))
            top.position = SCNVector3(0, 1.84, 0.02)
            top.scale = SCNVector3(1, 0.62, 1.02)
            upper.addChildNode(top)
            let button = SCNNode(geometry: Self.sphere(0.025, m))
            button.position = SCNVector3(0, 1.97, 0.02)
            upper.addChildNode(button)
            let visor = SCNNode(geometry: Self.box(0.28, 0.025, 0.2, 0.01, m))
            visor.position = SCNVector3(0, 1.85, 0.22) // gorra hacia atrás
            visor.eulerAngles.x = 0.12
            upper.addChildNode(visor)
        case .beanie:
            let b = SCNNode(geometry: Self.sphere(0.215, m))
            b.position = SCNVector3(0, 1.83, 0.02)
            b.scale = SCNVector3(1, 0.85, 1)
            upper.addChildNode(b)
            let fold = SCNNode(geometry: Self.cylinder(0.21, 0.07, m))
            fold.position = SCNVector3(0, 1.8, 0.02)
            upper.addChildNode(fold)
            let pom = SCNNode(geometry: Self.sphere(0.07, Mat.pbr(UIColor.white, roughness: 0.95)))
            pom.position = SCNVector3(0, 2.03, 0.02)
            upper.addChildNode(pom)
        case .crown:
            let ring = SCNNode(geometry: Self.cylinder(0.16, 0.1, m))
            ring.position = SCNVector3(0, 1.98, 0.02)
            upper.addChildNode(ring)
            for i in 0..<6 {
                let a = Float(i) / 6 * .pi * 2
                let cone = SCNCone(topRadius: 0, bottomRadius: 0.04, height: 0.1)
                cone.materials = [m]
                let n = SCNNode(geometry: cone)
                n.position = SCNVector3(cos(a) * 0.13, 2.08, 0.02 + sin(a) * 0.13)
                upper.addChildNode(n)
                let pearl = SCNNode(geometry: Self.sphere(0.015, Mat.pbr(UIColor.white, roughness: 0.2)))
                pearl.position = SCNVector3(cos(a) * 0.13, 2.135, 0.02 + sin(a) * 0.13)
                upper.addChildNode(pearl)
            }
            let gem = Mat.pbr(UIColor.red, roughness: 0.1)
            gem.emission.contents = UIColor(red: 0.5, green: 0, blue: 0, alpha: 1)
            let g = SCNNode(geometry: Self.sphere(0.03, gem))
            g.position = SCNVector3(0, 1.98, -0.16)
            upper.addChildNode(g)
        case .headphones:
            let band = SCNTorus(ringRadius: 0.215, pipeRadius: 0.022)
            band.materials = [m]
            let bn = SCNNode(geometry: band)
            bn.position = SCNVector3(0, 1.76, 0)
            bn.eulerAngles.x = .pi / 2
            bn.eulerAngles.z = .pi / 2
            upper.addChildNode(bn)
            let cupM = Mat.pbr(UIColor(red: 0.9, green: 0.2, blue: 0.9, alpha: 1), roughness: 0.4)
            cupM.emission.contents = UIColor(red: 0.3, green: 0, blue: 0.3, alpha: 1)
            for sx: Float in [-1, 1] {
                let cup = SCNNode(geometry: Self.cylinder(0.08, 0.07, cupM))
                cup.position = SCNVector3(sx * 0.2, 1.74, 0)
                cup.eulerAngles.z = .pi / 2
                upper.addChildNode(cup)
            }
        case .headband:
            let b = SCNNode(geometry: Self.cylinder(0.2, 0.06, m))
            b.position = SCNVector3(0, 1.84, 0.02)
            upper.addChildNode(b)
            for sx: Float in [-1, 1] {
                let tail = SCNNode(geometry: Self.box(0.05, 0.25, 0.015, 0, m))
                tail.position = SCNVector3(sx * 0.04, 1.73, 0.24)
                tail.eulerAngles.z = sx * 0.3
                tail.eulerAngles.x = 0.3
                upper.addChildNode(tail)
            }
        }
    }

    private func buildBackpack(_ style: BackpackStyle, accent: UIColor) {
        let holder = SCNNode()
        holder.position = SCNVector3(0, 1.2, 0.22)
        let dark = Mat.pbr(UIColor(white: 0.12, alpha: 1), roughness: 0.6, metalness: 0.4)
        var strapColor: UIColor?
        switch style {
        case .none:
            return
        case .classic:
            let c = UIColor(red: 0.18, green: 0.24, blue: 0.2, alpha: 1)
            strapColor = c
            let m = Self.cloth(c, tex: Self.fabricTex, roughness: 0.8)
            holder.addChildNode(SCNNode(geometry: Self.box(0.38, 0.44, 0.18, 0.07, m)))
            let flap = SCNNode(geometry: Self.box(0.36, 0.14, 0.2, 0.05, Mat.pbr(accent, roughness: 0.7)))
            flap.position = SCNVector3(0, 0.16, 0.01)
            holder.addChildNode(flap)
            let pocket = SCNNode(geometry: Self.box(0.26, 0.14, 0.06, 0.04, m))
            pocket.position = SCNVector3(0, -0.1, 0.1)
            holder.addChildNode(pocket)
            let zip = SCNNode(geometry: Self.box(0.22, 0.012, 0.01, 0, Mat.pbr(UIColor(white: 0.85, alpha: 1), roughness: 0.2, metalness: 1)))
            zip.position = SCNVector3(0, -0.04, 0.135)
            holder.addChildNode(zip)
        case .school:
            let c = UIColor(red: 0.95, green: 0.75, blue: 0.1, alpha: 1)
            strapColor = c
            let m = Self.cloth(c, tex: Self.fabricTex, roughness: 0.7)
            holder.addChildNode(SCNNode(geometry: Self.box(0.42, 0.5, 0.22, 0.1, m)))
            let pocket = SCNNode(geometry: Self.box(0.3, 0.2, 0.08, 0.05,
                                                    Self.cloth(UIColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1), tex: Self.fabricTex)))
            pocket.position = SCNVector3(0, -0.1, 0.12)
            holder.addChildNode(pocket)
            let patch = SCNNode(geometry: Self.cylinder(0.05, 0.01, Mat.pbr(UIColor.red, roughness: 0.6)))
            patch.eulerAngles.x = .pi / 2
            patch.position = SCNVector3(0.1, 0.12, 0.115)
            holder.addChildNode(patch)
        case .skateboard:
            strapColor = UIColor(white: 0.15, alpha: 1)
            let deck = SCNNode(geometry: Self.box(0.24, 0.85, 0.04, 0.1, Mat.pbr(UIColor(red: 0.9, green: 0.25, blue: 0.2, alpha: 1), roughness: 0.6)))
            deck.eulerAngles.z = 0.35
            deck.position = SCNVector3(0, 0, 0.06)
            for wy: Float in [-0.3, 0.3] {
                let truck = SCNNode(geometry: Self.box(0.2, 0.03, 0.03, 0.01, Mat.pbr(UIColor(white: 0.7, alpha: 1), roughness: 0.3, metalness: 1)))
                truck.position = SCNVector3(0, wy, 0.04)
                deck.addChildNode(truck)
                for wx: Float in [-0.09, 0.09] {
                    let w = SCNNode(geometry: Self.cylinder(0.04, 0.04, Mat.pbr(UIColor.white, roughness: 0.4)))
                    w.eulerAngles.z = .pi / 2
                    w.position = SCNVector3(wx, wy, 0.07)
                    deck.addChildNode(w)
                }
            }
            holder.addChildNode(deck)
        case .guitar:
            strapColor = UIColor(red: 0.4, green: 0.2, blue: 0.1, alpha: 1)
            let wood = Mat.pbr(UIColor(red: 0.75, green: 0.4, blue: 0.15, alpha: 1), roughness: 0.35)
            let g = SCNNode()
            let body1 = SCNNode(geometry: Self.sphere(0.2, wood)); body1.scale = SCNVector3(1, 1, 0.35)
            body1.position = SCNVector3(0, -0.15, 0)
            let body2 = SCNNode(geometry: Self.sphere(0.15, wood)); body2.scale = SCNVector3(1, 1, 0.35)
            body2.position = SCNVector3(0, 0.1, 0)
            let hole = SCNNode(geometry: Self.cylinder(0.05, 0.01, darkM()))
            hole.eulerAngles.x = .pi / 2
            hole.position = SCNVector3(0, -0.06, 0.075)
            let neck = SCNNode(geometry: Self.box(0.06, 0.6, 0.04, 0.01, dark))
            neck.position = SCNVector3(0, 0.5, 0)
            let headstock = SCNNode(geometry: Self.box(0.09, 0.12, 0.04, 0.02, wood))
            headstock.position = SCNVector3(0, 0.85, 0)
            [body1, body2, hole, neck, headstock].forEach { g.addChildNode($0) }
            g.eulerAngles.z = -0.5
            g.position = SCNVector3(0, -0.05, 0.08)
            holder.addChildNode(g)
        case .jetpack:
            strapColor = UIColor(white: 0.2, alpha: 1)
            let metal = Mat.pbr(UIColor(white: 0.8, alpha: 1), roughness: 0.25, metalness: 1)
            let plate = SCNNode(geometry: Self.box(0.3, 0.4, 0.06, 0.03, dark))
            plate.position = SCNVector3(0, 0, -0.04)
            holder.addChildNode(plate)
            for sx: Float in [-0.11, 0.11] {
                let tank = SCNNode(geometry: Self.capsule(0.1, 0.55, metal))
                tank.position = SCNVector3(sx, 0, 0.04)
                holder.addChildNode(tank)
                let stripe = SCNNode(geometry: Self.cylinder(0.102, 0.04, Mat.pbr(UIColor.red, roughness: 0.5)))
                stripe.position = SCNVector3(sx, 0.12, 0.04)
                holder.addChildNode(stripe)
                let nozzle = SCNNode(geometry: SCNCone(topRadius: 0.05, bottomRadius: 0.08, height: 0.1))
                nozzle.geometry?.materials = [dark]
                nozzle.position = SCNVector3(sx, -0.32, 0.04)
                holder.addChildNode(nozzle)
                if let flame = Self.makeEffect(.fire) {
                    flame.birthRate = 80
                    flame.particleSize = 0.12
                    flame.emitterShape = SCNSphere(radius: 0.03)
                    flame.emittingDirection = SCNVector3(0, -1, 0)
                    flame.particleVelocity = 1.5
                    let fn = SCNNode()
                    fn.position = SCNVector3(sx, -0.38, 0.04)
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
                for i in 0..<4 {
                    let f = SCNNode(geometry: Self.box(0.62 - CGFloat(i) * 0.1, 0.13, 0.03, 0.06, feather))
                    f.position = SCNVector3(sx * (0.3 - Float(i) * 0.03), 0.14 - Float(i) * 0.12, 0)
                    f.eulerAngles.z = sx * (0.5 - Float(i) * 0.17)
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
        upper.addChildNode(holder)

        // Correas que pasan por encima de los hombros y bajan por el pecho
        if let sc = strapColor {
            let sm = Mat.pbr(sc, roughness: 0.7)
            for sx: Float in [-0.13, 0.13] {
                let top = SCNNode(geometry: Self.box(0.06, 0.02, 0.34, 0.008, sm))
                top.position = SCNVector3(sx, 1.46, 0.02)
                upper.addChildNode(top)
                let front = SCNNode(geometry: Self.box(0.06, 0.34, 0.02, 0.008, sm))
                front.position = SCNVector3(sx, 1.29, -0.158)
                upper.addChildNode(front)
            }
        }
    }

    private func darkM() -> SCNMaterial { Mat.pbr(UIColor(white: 0.05, alpha: 1), roughness: 0.6) }

    private func arm(_ shoulder: SCNNode, elbow: SCNNode, side: Float, at p: SCNVector3,
                     sleeve: SCNMaterial, skin: SCNMaterial) {
        shoulder.position = p
        upper.addChildNode(shoulder)
        // Brazo superior: piel + manga corta
        let upperArm = SCNNode(geometry: Self.capsule(0.068, 0.32, skin))
        upperArm.position = SCNVector3(0, -0.15, 0)
        shoulder.addChildNode(upperArm)
        let sleeveN = SCNNode(geometry: Self.capsule(0.088, 0.22, sleeve))
        sleeveN.position = SCNVector3(0, -0.07, 0)
        shoulder.addChildNode(sleeveN)
        // Codo y antebrazo
        elbow.position = SCNVector3(0, -0.3, 0)
        shoulder.addChildNode(elbow)
        let fore = SCNNode(geometry: Self.capsule(0.06, 0.3, skin))
        fore.position = SCNVector3(0, -0.13, 0)
        elbow.addChildNode(fore)
        // Mano: palma + pulgar + dedos
        let palm = SCNNode(geometry: Self.box(0.075, 0.09, 0.045, 0.02, skin))
        palm.position = SCNVector3(0, -0.31, 0)
        elbow.addChildNode(palm)
        let fingers = SCNNode(geometry: Self.box(0.07, 0.05, 0.04, 0.018, skin))
        fingers.position = SCNVector3(0, -0.365, -0.008)
        fingers.eulerAngles.x = 0.4
        elbow.addChildNode(fingers)
        let thumb = SCNNode(geometry: Self.capsule(0.017, 0.07, skin))
        thumb.position = SCNVector3(-side * 0.035, -0.3, -0.025)
        thumb.eulerAngles.z = side * 0.5
        elbow.addChildNode(thumb)
    }

    private func leg(_ hip: SCNNode, knee: SCNNode, at p: SCNVector3, pants: SCNMaterial,
                     shoe: SCNMaterial, sole: SCNMaterial, accent: SCNMaterial) {
        hip.position = p
        rig.addChildNode(hip)
        let thigh = SCNNode(geometry: Self.capsule(0.1, 0.44, pants))
        thigh.position = SCNVector3(0, -0.2, 0)
        hip.addChildNode(thigh)
        knee.position = SCNVector3(0, -0.4, 0)
        hip.addChildNode(knee)
        let shin = SCNNode(geometry: Self.capsule(0.085, 0.4, pants))
        shin.position = SCNVector3(0, -0.17, 0)
        knee.addChildNode(shin)
        let cuff = SCNNode(geometry: Self.cylinder(0.088, 0.04, pants))
        cuff.position = SCNVector3(0, -0.3, 0)
        knee.addChildNode(cuff)
        // Tenis: cuerpo, punta, suela, franja y agujetas
        let body = SCNNode(geometry: Self.box(0.16, 0.1, 0.26, 0.045, shoe))
        body.position = SCNVector3(0, -0.34, -0.04)
        knee.addChildNode(body)
        let toe = SCNNode(geometry: Self.sphere(0.075, shoe))
        toe.position = SCNVector3(0, -0.355, -0.15)
        toe.scale = SCNVector3(1.05, 0.7, 0.9)
        knee.addChildNode(toe)
        let soleN = SCNNode(geometry: Self.box(0.17, 0.035, 0.32, 0.015, sole))
        soleN.position = SCNVector3(0, -0.39, -0.06)
        knee.addChildNode(soleN)
        for sx: Float in [-1, 1] {
            let stripe = SCNNode(geometry: Self.box(0.01, 0.03, 0.14, 0.005, accent))
            stripe.position = SCNVector3(sx * 0.081, -0.34, -0.05)
            stripe.eulerAngles.x = 0.35
            knee.addChildNode(stripe)
        }
        let laceM = Mat.pbr(UIColor.white, roughness: 0.8)
        for i in 0..<3 {
            let lace = SCNNode(geometry: Self.box(0.07, 0.01, 0.015, 0.003, laceM))
            lace.position = SCNVector3(0, -0.288, -0.07 - Float(i) * 0.035)
            knee.addChildNode(lace)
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
        let sn = sin(phase)
        let amp: Float = running ? 0.95 : 0.06
        let s = sn * amp

        // Caderas, rodillas, hombros, codos
        var hl: Float, hr: Float, kl: Float, kr: Float
        var sl: Float, sr: Float, el: Float, er: Float
        if airborne && !sliding {
            hl = 1.2; kl = -1.5
            hr = -0.3; kr = -1.1
            sl = 2.3; sr = 1.7
            el = 0.5; er = 0.6
            rig.position.y = 0
        } else if running {
            hl = s; hr = -s
            kl = -(0.2 + max(0, -sn) * 1.4)
            kr = -(0.2 + max(0, sn) * 1.4)
            sl = -s * 0.9; sr = s * 0.9
            el = 1.3 + max(0, -sn) * 0.3
            er = 1.3 + max(0, sn) * 0.3
            rig.position.y = abs(sn) * 0.07 * (1 - b)
        } else {
            // Respiración en el lobby
            hl = s; hr = -s
            kl = -0.05; kr = -0.05
            sl = -0.04; sr = 0.04
            el = 0.18 + sin(phase * 0.8) * 0.04
            er = 0.18 - sin(phase * 0.8) * 0.04
            rig.position.y = sin(phase * 1.3) * 0.008
        }
        // Mezcla con la pose de rodar
        hl = hl * (1 - b) + 0.2 * b
        hr = hr * (1 - b) + 0.35 * b
        kl = kl * (1 - b) - 0.4 * b
        kr = kr * (1 - b) - 0.2 * b
        sl = sl * (1 - b) + 2.6 * b
        sr = sr * (1 - b) + 2.6 * b
        el = el * (1 - b) + 0.3 * b
        er = er * (1 - b) + 0.3 * b

        leftLeg.eulerAngles.x = hl
        rightLeg.eulerAngles.x = hr
        leftKnee.eulerAngles.x = kl
        rightKnee.eulerAngles.x = kr
        leftArm.eulerAngles = SCNVector3(sl, 0, airborne ? -0.3 : (running ? 0 : -0.07))
        rightArm.eulerAngles = SCNVector3(sr, 0, airborne ? 0.3 : (running ? 0 : 0.07))
        leftElbow.eulerAngles.x = el
        rightElbow.eulerAngles.x = er
        upper.eulerAngles.y = running ? sn * 0.14 * (1 - b) : 0
        rig.eulerAngles.x = (running ? -0.12 : 0) * (1 - b) + 1.25 * b
    }

    func crash() {
        isCrashed = true
        setTrail(false)
        rig.runAction(.rotateTo(x: 1.45, y: 0.4, z: 0.2, duration: 0.25))
        leftArm.eulerAngles = SCNVector3(2.6, 0, -0.6)
        rightArm.eulerAngles = SCNVector3(2.6, 0, 0.6)
        leftElbow.eulerAngles.x = 0.2
        rightElbow.eulerAngles.x = 0.2
        leftKnee.eulerAngles.x = -0.6
        rightKnee.eulerAngles.x = -0.2
    }

    func reset() {
        isCrashed = false
        rig.removeAllActions()
        rig.eulerAngles = SCNVector3Zero
        rig.position = SCNVector3Zero
        upper.eulerAngles = SCNVector3Zero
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
