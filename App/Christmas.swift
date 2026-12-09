import SceneKit
import UIKit

/// Todo lo navideño: cielo de noche con estrellas y luna, nieve, árboles con luces,
/// renos, muñecos de nieve, regalos, bastones de dulce, guirnaldas y el trineo de Santa.
enum Xmas {

    // MARK: - Cielo y colores
    static let horizon = UIColor(red: 0.5, green: 0.48, blue: 0.66, alpha: 1)

    static let sky: UIImage = Tex.image(CGSize(width: 2048, height: 1024)) { c, s in
        let space = CGColorSpaceCreateDeviceRGB()
        let colors = [UIColor(red: 0.02, green: 0.04, blue: 0.14, alpha: 1).cgColor,
                      UIColor(red: 0.08, green: 0.1, blue: 0.3, alpha: 1).cgColor,
                      UIColor(red: 0.34, green: 0.32, blue: 0.56, alpha: 1).cgColor,
                      Xmas.horizon.cgColor,
                      UIColor(red: 0.74, green: 0.76, blue: 0.86, alpha: 1).cgColor,
                      UIColor(red: 0.8, green: 0.82, blue: 0.9, alpha: 1).cgColor] as CFArray
        let locs: [CGFloat] = [0, 0.28, 0.45, 0.5, 0.53, 1]
        if let g = CGGradient(colorsSpace: space, colors: colors, locations: locs) {
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: s.height), options: [])
        }
        // Estrellas
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<900 {
            let y = CGFloat.random(in: 0..<(s.height * 0.42), using: &rng)
            let a = CGFloat.random(in: 0.3...1, using: &rng) * (1 - y / (s.height * 0.45))
            let r = CGFloat.random(in: 1...2.6, using: &rng)
            c.setFillColor(UIColor(white: 1, alpha: a).cgColor)
            c.fillEllipse(in: CGRect(x: CGFloat.random(in: 0..<s.width, using: &rng), y: y, width: r, height: r))
        }
        // Luna con halo
        let moon = CGPoint(x: s.width * 0.3, y: s.height * 0.2)
        let glow = [UIColor(red: 0.9, green: 0.92, blue: 1, alpha: 0.45).cgColor,
                    UIColor(red: 0.6, green: 0.65, blue: 1, alpha: 0).cgColor] as CFArray
        let gl: [CGFloat] = [0, 1]
        if let g = CGGradient(colorsSpace: space, colors: glow, locations: gl) {
            c.drawRadialGradient(g, startCenter: moon, startRadius: 0, endCenter: moon, endRadius: 140, options: [])
        }
        c.setFillColor(UIColor(red: 1, green: 0.98, blue: 0.9, alpha: 1).cgColor)
        c.fillEllipse(in: CGRect(x: moon.x - 30, y: moon.y - 30, width: 60, height: 60))
        c.setFillColor(UIColor(red: 0.85, green: 0.83, blue: 0.78, alpha: 0.5).cgColor)
        c.fillEllipse(in: CGRect(x: moon.x - 12, y: moon.y - 8, width: 14, height: 12))
        c.fillEllipse(in: CGRect(x: moon.x + 6, y: moon.y + 6, width: 9, height: 8))
    }

    static let snowTex: UIImage = Tex.image(CGSize(width: 256, height: 256)) { c, s in
        c.setFillColor(UIColor(red: 0.93, green: 0.95, blue: 1, alpha: 1).cgColor)
        c.fill(CGRect(origin: .zero, size: s))
        Tex.noise(c, s, count: 1800, range: 0.82...1.0, alpha: 0.5, maxSize: 3)
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<120 {
            c.setFillColor(UIColor(red: 0.75, green: 0.82, blue: 0.95, alpha: 0.5).cgColor)
            c.fill(CGRect(x: CGFloat.random(in: 0..<s.width, using: &rng),
                          y: CGFloat.random(in: 0..<s.height, using: &rng), width: 2, height: 2))
        }
    }

    static func snowMaterial(scaleX: Float, scaleY: Float) -> SCNMaterial {
        let m = Mat.pbr(snowTex, roughness: 0.75)
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(scaleX, scaleY, 1)
        return m
    }

    static let snowPlain: SCNMaterial = Mat.pbr(UIColor(red: 0.95, green: 0.97, blue: 1, alpha: 1), roughness: 0.7)

    // MARK: - Focos de colores (parpadean)
    static let bulbColors: [UIColor] = [
        UIColor(red: 1, green: 0.15, blue: 0.15, alpha: 1), UIColor(red: 0.1, green: 1, blue: 0.3, alpha: 1),
        UIColor(red: 0.2, green: 0.45, blue: 1, alpha: 1), UIColor(red: 1, green: 0.8, blue: 0.1, alpha: 1),
        UIColor(red: 1, green: 0.9, blue: 0.75, alpha: 1)
    ]

    static let bulbMats: [SCNMaterial] = Xmas.bulbColors.map { col in
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = col.blend(0.4)
        m.emission.contents = col
        return m
    }

    static let bulbGeos: [SCNGeometry] = Xmas.bulbMats.map { m in
        let g = SCNSphere(radius: 0.055)
        g.segmentCount = 10
        g.materials = [m]
        return g
    }

    static let warmLight: SCNMaterial = {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = UIColor(red: 1, green: 0.92, blue: 0.75, alpha: 1)
        m.emission.contents = UIColor(red: 1, green: 0.85, blue: 0.6, alpha: 1)
        m.emission.intensity = 0.9
        return m
    }()

    static func bulb(_ i: Int) -> SCNNode {
        SCNNode(geometry: bulbGeos[((i % bulbGeos.count) + bulbGeos.count) % bulbGeos.count])
    }

    /// Hace que las luces parpadeen en ondas de colores.
    static func animateLights(_ t: Double) {
        for (i, m) in bulbMats.enumerated() {
            let v = 0.5 + 0.5 * sin(t * 2.4 + Double(i) * 1.25)
            m.emission.intensity = CGFloat(0.25 + 1.6 * v)
        }
        warmLight.emission.intensity = CGFloat(0.8 + 0.25 * sin(t * 1.7))
    }

    // MARK: - Nieve cayendo
    static func makeSnowfall() -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.particleImage = Tex.softDot
        ps.birthRate = 1600
        ps.particleLifeSpan = 7
        ps.emitterShape = SCNBox(width: 50, height: 1, length: 70, chamferRadius: 0)
        ps.birthLocation = .volume
        ps.emittingDirection = SCNVector3(0, -1, 0)
        ps.spreadingAngle = 18
        ps.particleVelocity = 2.2
        ps.particleVelocityVariation = 0.9
        ps.acceleration = SCNVector3(0.5, 0, 0)
        ps.particleSize = 0.075
        ps.particleSizeVariation = 0.045
        ps.particleColor = UIColor(white: 1, alpha: 0.92)
        ps.particleColorVariation = SCNVector4(0, 0, 0, 0.2)
        ps.particleAngularVelocity = 60
        ps.blendMode = .alpha
        ps.isLightingEnabled = false
        ps.warmupDuration = 6
        return ps
    }

    // MARK: - Árbol de Navidad
    static func starShape(radius: CGFloat, depth: CGFloat) -> SCNShape {
        let p = UIBezierPath()
        for i in 0..<10 {
            let r = i % 2 == 0 ? radius : radius * 0.42
            let a = CGFloat(i) * .pi / 5 + .pi / 2
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.close()
        let shape = SCNShape(path: p, extrusionDepth: depth)
        shape.chamferRadius = depth * 0.3
        return shape
    }

    static func makeTree(height H: Float) -> SCNNode {
        let root = SCNNode()
        var rng = SystemRandomNumberGenerator()
        let R = H * 0.3
        let base: Float = 0.45
        let crownH = H - base

        let trunk = SCNNode(geometry: RunnerNode.cylinder(CGFloat(H * 0.045), CGFloat(base + 0.2),
                                                          Mat.pbr(UIColor(red: 0.35, green: 0.22, blue: 0.12, alpha: 1), roughness: 0.9)))
        trunk.position = SCNVector3(0, (base + 0.2) / 2, 0)
        root.addChildNode(trunk)

        let green = Mat.pbr(UIColor(red: 0.04, green: 0.28, blue: 0.14, alpha: 1), roughness: 0.85)
        let snow = Xmas.snowPlain
        let tiers = 4
        for i in 0..<tiers {
            let t0 = Float(i) / Float(tiers)
            let r = R * (1 - t0 * 0.72)
            let h = crownH * 0.42
            let y = base + crownH * t0 * 0.78
            let cone = SCNCone(topRadius: 0, bottomRadius: CGFloat(r), height: CGFloat(h))
            cone.radialSegmentCount = 20
            cone.materials = [green]
            let cn = SCNNode(geometry: cone)
            cn.position = SCNVector3(0, y + h / 2, 0)
            root.addChildNode(cn)
            let capH = h * 0.45
            let cap = SCNCone(topRadius: 0, bottomRadius: CGFloat(r * 0.56), height: CGFloat(capH))
            cap.radialSegmentCount = 20
            cap.materials = [snow]
            let capN = SCNNode(geometry: cap)
            capN.position = SCNVector3(0, y + h - capH / 2 + 0.01, 0)
            root.addChildNode(capN)
            // Borde de nieve en cada piso
            let rim = SCNTorus(ringRadius: CGFloat(r * 0.93), pipeRadius: CGFloat(H * 0.012))
            rim.materials = [snow]
            let rimN = SCNNode(geometry: rim)
            rimN.position = SCNVector3(0, y + 0.04, 0)
            root.addChildNode(rimN)
        }

        // Serie de luces en espiral
        let n = Int(H * 16)
        for k in 0..<n {
            let u = 0.04 + 0.9 * Float(k) / Float(n)
            let y = base + u * crownH
            let rad = R * (1 - u) * 0.95 + 0.05
            let ang = u * .pi * 2 * 4.5
            let b = bulb(k)
            b.position = SCNVector3(cos(ang) * rad, y, sin(ang) * rad)
            root.addChildNode(b)
        }

        // Esferas
        let ornMats = [
            Mat.pbr(UIColor(red: 0.85, green: 0.05, blue: 0.1, alpha: 1), roughness: 0.15, metalness: 0.9),
            Mat.pbr(UIColor(red: 1, green: 0.78, blue: 0.2, alpha: 1), roughness: 0.15, metalness: 1),
            Mat.pbr(UIColor(white: 0.85, alpha: 1), roughness: 0.1, metalness: 1),
            Mat.pbr(UIColor(red: 0.2, green: 0.3, blue: 0.9, alpha: 1), roughness: 0.15, metalness: 0.9)
        ]
        for i in 0..<18 {
            let u = Float.random(in: 0.08...0.8, using: &rng)
            let ang = Float.random(in: 0..<(Float.pi * 2), using: &rng)
            let rad = R * (1 - u) * 0.92 + 0.03
            let o = SCNNode(geometry: RunnerNode.sphere(CGFloat(H * 0.024), ornMats[i % ornMats.count]))
            o.position = SCNVector3(cos(ang) * rad, base + u * crownH - 0.05, sin(ang) * rad)
            root.addChildNode(o)
        }

        // Estrella en la punta
        let starM = Mat.pbr(UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1), roughness: 0.2, metalness: 1)
        starM.emission.contents = UIColor(red: 1, green: 0.75, blue: 0.2, alpha: 1)
        let star = SCNNode(geometry: starShape(radius: CGFloat(H * 0.07), depth: CGFloat(H * 0.025)))
        star.geometry?.materials = [starM]
        star.position = SCNVector3(0, H + H * 0.03, 0)
        root.addChildNode(star)

        // Regalos al pie del árbol
        let gifts = makeGifts(scale: H * 0.11)
        gifts.position = SCNVector3(R * 0.55, 0, -R * 0.75)
        root.addChildNode(gifts)
        return root
    }

    // MARK: - Regalos
    static func makeGifts(scale: Float = 0.5) -> SCNNode {
        let root = SCNNode()
        let specs: [(UIColor, UIColor, Float, Float, Float)] = [
            (UIColor(red: 0.85, green: 0.1, blue: 0.15, alpha: 1), UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1), 1.0, 0, 0),
            (UIColor(red: 0.1, green: 0.55, blue: 0.3, alpha: 1), UIColor(red: 0.95, green: 0.1, blue: 0.15, alpha: 1), 0.75, 1.0, 0.4),
            (UIColor(red: 0.2, green: 0.35, blue: 0.85, alpha: 1), UIColor(white: 0.95, alpha: 1), 0.6, -0.2, 0.95),
            (UIColor(red: 0.95, green: 0.85, blue: 0.85, alpha: 1), UIColor(red: 0.85, green: 0.1, blue: 0.4, alpha: 1), 0.5, 0.15, 0.2)
        ]
        for (i, sp) in specs.enumerated() {
            let size = CGFloat(sp.2 * scale)
            let paper = Mat.pbr(sp.0, roughness: 0.5)
            let ribbon = Mat.pbr(sp.1, roughness: 0.3, metalness: 0.4)
            let g = SCNNode()
            let box = SCNNode(geometry: RunnerNode.box(size, size, size, size * 0.04, paper))
            g.addChildNode(box)
            let r1 = SCNNode(geometry: RunnerNode.box(size * 0.16, size * 1.02, size * 1.02, 0, ribbon))
            let r2 = SCNNode(geometry: RunnerNode.box(size * 1.02, size * 1.02, size * 0.16, 0, ribbon))
            g.addChildNode(r1)
            g.addChildNode(r2)
            for sx: Float in [-1, 1] {
                let bow = SCNNode(geometry: RunnerNode.sphere(size * 0.14, ribbon))
                bow.position = SCNVector3(sx * Float(size) * 0.12, Float(size) * 0.55, 0)
                bow.scale = SCNVector3(1.3, 0.7, 0.6)
                g.addChildNode(bow)
            }
            let y = i == 3 ? Float(specs[0].2 * scale) + Float(size) / 2 : Float(size) / 2
            g.position = SCNVector3(sp.3 * scale, y, sp.4 * scale)
            g.eulerAngles.y = Float(i) * 0.5
            root.addChildNode(g)
        }
        return root
    }

    // MARK: - Reno
    /// Reno mirando hacia +x. `lit` = decoración de alambre con luces.
    static func makeReindeer(lit: Bool, rudolph: Bool = false) -> SCNNode {
        let root = SCNNode()
        let fur: SCNMaterial
        let legM: SCNMaterial
        let antlerM: SCNMaterial
        let light: SCNMaterial
        if lit {
            fur = warmLight; legM = warmLight; antlerM = warmLight; light = warmLight
        } else {
            fur = Mat.pbr(UIColor(red: 0.45, green: 0.29, blue: 0.17, alpha: 1), roughness: 0.9)
            legM = Mat.pbr(UIColor(red: 0.32, green: 0.2, blue: 0.12, alpha: 1), roughness: 0.9)
            antlerM = Mat.pbr(UIColor(red: 0.82, green: 0.74, blue: 0.56, alpha: 1), roughness: 0.6)
            light = Mat.pbr(UIColor(white: 0.95, alpha: 1), roughness: 0.9)
        }
        let dark = Mat.pbr(UIColor(white: 0.06, alpha: 1), roughness: 0.3)

        let body = SCNNode(geometry: RunnerNode.capsule(0.22, 0.95, fur))
        body.eulerAngles.z = .pi / 2
        body.position = SCNVector3(0, 0.85, 0)
        root.addChildNode(body)
        let belly = SCNNode(geometry: RunnerNode.capsule(0.17, 0.6, light))
        belly.eulerAngles.z = .pi / 2
        belly.position = SCNVector3(0.05, 0.75, 0)
        if !lit { root.addChildNode(belly) }

        // Patas (con nombre para animarlas)
        for (lx, lz) in [(Float(0.3), Float(0.12)), (0.3, -0.12), (-0.32, 0.12), (-0.32, -0.12)] {
            let pivot = SCNNode()
            pivot.name = lx > 0 ? "legF" : "legB"
            pivot.position = SCNVector3(lx, 0.78, lz)
            let upperLeg = SCNNode(geometry: RunnerNode.capsule(0.06, 0.42, legM))
            upperLeg.position = SCNVector3(0, -0.2, 0)
            pivot.addChildNode(upperLeg)
            let lowerLeg = SCNNode(geometry: RunnerNode.capsule(0.04, 0.4, legM))
            lowerLeg.position = SCNVector3(0, -0.52, 0)
            pivot.addChildNode(lowerLeg)
            let hoof = SCNNode(geometry: RunnerNode.cylinder(0.045, 0.06, lit ? warmLight : dark))
            hoof.position = SCNVector3(0, -0.74, 0)
            pivot.addChildNode(hoof)
            root.addChildNode(pivot)
        }

        // Cuello y cabeza
        let neck = SCNNode(geometry: RunnerNode.capsule(0.11, 0.5, fur))
        neck.eulerAngles.z = -0.6
        neck.position = SCNVector3(0.52, 1.13, 0)
        root.addChildNode(neck)
        let head = SCNNode(geometry: RunnerNode.sphere(0.15, fur))
        head.position = SCNVector3(0.72, 1.4, 0)
        head.scale = SCNVector3(1.25, 0.9, 0.85)
        root.addChildNode(head)
        let snout = SCNNode(geometry: RunnerNode.sphere(0.09, lit ? warmLight : light))
        snout.position = SCNVector3(0.88, 1.35, 0)
        root.addChildNode(snout)

        let noseM: SCNMaterial
        if rudolph {
            noseM = Mat.pbr(UIColor.red, roughness: 0.2)
            noseM.emission.contents = UIColor(red: 1, green: 0.05, blue: 0.05, alpha: 1)
            noseM.emission.intensity = 2
        } else {
            noseM = lit ? warmLight : dark
        }
        let nose = SCNNode(geometry: RunnerNode.sphere(rudolph ? 0.055 : 0.04, noseM))
        nose.position = SCNVector3(0.97, 1.37, 0)
        root.addChildNode(nose)

        for sz: Float in [-1, 1] {
            if !lit {
                let eye = SCNNode(geometry: RunnerNode.sphere(0.022, dark))
                eye.position = SCNVector3(0.8, 1.45, sz * 0.085)
                root.addChildNode(eye)
            }
            let ear = SCNNode(geometry: RunnerNode.sphere(0.06, fur))
            ear.position = SCNVector3(0.62, 1.5, sz * 0.13)
            ear.scale = SCNVector3(0.5, 0.35, 1.3)
            root.addChildNode(ear)

            // Cuernos ramificados
            let antler = SCNNode()
            antler.position = SCNVector3(0.68, 1.5, sz * 0.07)
            antler.eulerAngles = SCNVector3(sz * 0.45, 0, 0.35)
            let beam = SCNNode(geometry: RunnerNode.cylinder(0.02, 0.42, antlerM))
            beam.position = SCNVector3(0, 0.21, 0)
            antler.addChildNode(beam)
            for (by, len, ang) in [(Float(0.14), CGFloat(0.16), Float(-1.0)), (0.27, 0.18, -0.9), (0.38, 0.14, 0.6)] {
                let br = SCNNode(geometry: RunnerNode.cylinder(0.014, len, antlerM))
                br.position = SCNVector3(-sin(ang) * Float(len) / 2, by + cos(ang) * Float(len) / 2, 0)
                br.eulerAngles.z = ang
                antler.addChildNode(br)
            }
            root.addChildNode(antler)
        }

        let tail = SCNNode(geometry: RunnerNode.sphere(0.07, lit ? warmLight : light))
        tail.position = SCNVector3(-0.6, 1.0, 0)
        root.addChildNode(tail)

        // Collar con cascabel
        let collarM = Mat.pbr(UIColor(red: 0.8, green: 0.05, blue: 0.1, alpha: 1), roughness: 0.5)
        let collar = SCNNode(geometry: SCNTorus(ringRadius: 0.12, pipeRadius: 0.025))
        collar.geometry?.materials = [collarM]
        collar.position = SCNVector3(0.47, 1.05, 0)
        collar.eulerAngles.z = -0.6
        root.addChildNode(collar)
        let bell = SCNNode(geometry: RunnerNode.sphere(0.04, Mat.pbr(UIColor(red: 1, green: 0.8, blue: 0.2, alpha: 1), roughness: 0.15, metalness: 1)))
        bell.position = SCNVector3(0.58, 0.95, 0)
        root.addChildNode(bell)
        return root
    }

    /// Patas galopando (para los renos del trineo).
    static func gallop(_ reindeer: SCNNode, offset: Double) {
        reindeer.enumerateChildNodes { n, _ in
            guard let name = n.name, name == "legF" || name == "legB" else { return }
            let dir: CGFloat = name == "legF" ? 1 : -1
            n.eulerAngles.z = Float(dir * 0.45)
            let swing = SCNAction.sequence([
                .rotateTo(x: 0, y: 0, z: -dir * 0.6, duration: 0.22),
                .rotateTo(x: 0, y: 0, z: dir * 0.6, duration: 0.22)
            ])
            n.runAction(.sequence([.wait(duration: offset), .repeatForever(swing)]))
        }
    }

    // MARK: - Santa y su trineo
    static func makeSanta() -> SCNNode {
        let root = SCNNode()
        let red = Mat.pbr(UIColor(red: 0.8, green: 0.05, blue: 0.08, alpha: 1), roughness: 0.75)
        let fur = Mat.pbr(UIColor(white: 0.98, alpha: 1), roughness: 0.95)
        let skin = Mat.pbr(UIColor(red: 0.96, green: 0.76, blue: 0.64, alpha: 1), roughness: 0.5)
        let black = Mat.pbr(UIColor(white: 0.06, alpha: 1), roughness: 0.4)
        let gold = Mat.pbr(UIColor(red: 1, green: 0.8, blue: 0.25, alpha: 1), roughness: 0.15, metalness: 1)

        let body = SCNNode(geometry: RunnerNode.sphere(0.36, red))
        body.position = SCNVector3(0, 0.36, 0)
        body.scale = SCNVector3(1, 1.1, 1)
        root.addChildNode(body)
        let furLine = SCNNode(geometry: RunnerNode.box(0.06, 0.6, 0.08, 0.03, fur))
        furLine.position = SCNVector3(0.34, 0.4, 0)
        root.addChildNode(furLine)
        let belt = SCNNode(geometry: RunnerNode.cylinder(0.37, 0.09, black))
        belt.position = SCNVector3(0, 0.28, 0)
        root.addChildNode(belt)
        let buckle = SCNNode(geometry: RunnerNode.box(0.03, 0.11, 0.13, 0.01, gold))
        buckle.position = SCNVector3(0.37, 0.28, 0)
        root.addChildNode(buckle)

        let head = SCNNode(geometry: RunnerNode.sphere(0.17, skin))
        head.position = SCNVector3(0.02, 0.88, 0)
        root.addChildNode(head)
        let cheeks = Mat.pbr(UIColor(red: 1, green: 0.55, blue: 0.55, alpha: 1), roughness: 0.5)
        for sz: Float in [-1, 1] {
            let ch = SCNNode(geometry: RunnerNode.sphere(0.045, cheeks))
            ch.position = SCNVector3(0.15, 0.86, sz * 0.08)
            root.addChildNode(ch)
            let eye = SCNNode(geometry: RunnerNode.sphere(0.022, black))
            eye.position = SCNVector3(0.16, 0.93, sz * 0.06)
            root.addChildNode(eye)
            let brow = SCNNode(geometry: RunnerNode.box(0.03, 0.025, 0.07, 0.01, fur))
            brow.position = SCNVector3(0.16, 0.975, sz * 0.065)
            root.addChildNode(brow)
            let stache = SCNNode(geometry: RunnerNode.sphere(0.06, fur))
            stache.position = SCNVector3(0.17, 0.83, sz * 0.05)
            stache.scale = SCNVector3(0.6, 0.6, 1.3)
            root.addChildNode(stache)
        }
        let nose = SCNNode(geometry: RunnerNode.sphere(0.035, cheeks))
        nose.position = SCNVector3(0.19, 0.88, 0)
        root.addChildNode(nose)
        let beard = SCNNode(geometry: RunnerNode.sphere(0.19, fur))
        beard.position = SCNVector3(0.1, 0.72, 0)
        beard.scale = SCNVector3(0.7, 1.15, 1)
        root.addChildNode(beard)

        // Gorro
        let hat = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.17, height: 0.42))
        hat.geometry?.materials = [red]
        hat.position = SCNVector3(-0.05, 1.12, 0)
        hat.eulerAngles.z = 0.55
        root.addChildNode(hat)
        let rim = SCNNode(geometry: SCNTorus(ringRadius: 0.165, pipeRadius: 0.045))
        rim.geometry?.materials = [fur]
        rim.position = SCNVector3(0.01, 0.99, 0)
        root.addChildNode(rim)
        let pom = SCNNode(geometry: RunnerNode.sphere(0.065, fur))
        pom.position = SCNVector3(-0.2, 1.3, 0)
        root.addChildNode(pom)

        // Brazos sosteniendo las riendas
        for sz: Float in [-1, 1] {
            let arm = SCNNode(geometry: RunnerNode.capsule(0.08, 0.45, red))
            arm.position = SCNVector3(0.22, 0.5, sz * 0.3)
            arm.eulerAngles.z = -1.1
            root.addChildNode(arm)
            let cuff = SCNNode(geometry: RunnerNode.cylinder(0.085, 0.06, fur))
            cuff.position = SCNVector3(0.39, 0.42, sz * 0.3)
            cuff.eulerAngles.z = -1.1
            root.addChildNode(cuff)
            let mitt = SCNNode(geometry: RunnerNode.sphere(0.075, black))
            mitt.position = SCNVector3(0.46, 0.39, sz * 0.3)
            root.addChildNode(mitt)
        }
        return root
    }

    static func makeSleighTeam() -> SCNNode {
        let group = SCNNode()
        let red = Mat.pbr(UIColor(red: 0.75, green: 0.04, blue: 0.08, alpha: 1), roughness: 0.3, metalness: 0.3)
        let gold = Mat.pbr(UIColor(red: 1, green: 0.8, blue: 0.25, alpha: 1), roughness: 0.15, metalness: 1)
        let velvet = Mat.pbr(UIColor(red: 0.05, green: 0.35, blue: 0.15, alpha: 1), roughness: 0.9)
        let sackM = Mat.pbr(UIColor(red: 0.55, green: 0.38, blue: 0.22, alpha: 1), roughness: 0.95)

        // Trineo
        let sleigh = SCNNode()
        let body = SCNNode(geometry: RunnerNode.box(1.6, 0.55, 1.0, 0.15, red))
        body.position = SCNVector3(0, 0.75, 0)
        sleigh.addChildNode(body)
        let back = SCNNode(geometry: RunnerNode.box(0.28, 0.8, 1.0, 0.12, red))
        back.position = SCNVector3(-0.72, 1.15, 0)
        sleigh.addChildNode(back)
        let curl = SCNNode(geometry: RunnerNode.cylinder(0.3, 1.0, red))
        curl.eulerAngles.x = .pi / 2
        curl.position = SCNVector3(0.78, 0.98, 0)
        sleigh.addChildNode(curl)
        for sz: Float in [-0.5, 0.5] {
            let trim = SCNNode(geometry: RunnerNode.box(1.62, 0.06, 0.06, 0.02, gold))
            trim.position = SCNVector3(0, 1.03, sz)
            sleigh.addChildNode(trim)
            let swirl = SCNNode(geometry: SCNTorus(ringRadius: 0.2, pipeRadius: 0.025))
            swirl.geometry?.materials = [gold]
            swirl.eulerAngles.x = .pi / 2
            swirl.position = SCNVector3(0.0, 0.75, sz * 1.03)
            sleigh.addChildNode(swirl)
            let runner = SCNNode(geometry: RunnerNode.box(2.0, 0.06, 0.06, 0.02, gold))
            runner.position = SCNVector3(0.05, 0.2, sz * 0.9)
            sleigh.addChildNode(runner)
            let tip = SCNNode(geometry: SCNTorus(ringRadius: 0.17, pipeRadius: 0.03))
            tip.geometry?.materials = [gold]
            tip.eulerAngles.x = .pi / 2
            tip.position = SCNVector3(1.05, 0.37, sz * 0.9)
            sleigh.addChildNode(tip)
            for sx: Float in [-0.5, 0.5] {
                let strut = SCNNode(geometry: RunnerNode.cylinder(0.025, 0.3, gold))
                strut.position = SCNVector3(sx, 0.36, sz * 0.9)
                sleigh.addChildNode(strut)
            }
        }
        let seat = SCNNode(geometry: RunnerNode.box(0.6, 0.12, 0.9, 0.05, velvet))
        seat.position = SCNVector3(-0.25, 1.04, 0)
        sleigh.addChildNode(seat)

        // Costal de regalos
        let sack = SCNNode(geometry: RunnerNode.sphere(0.42, sackM))
        sack.position = SCNVector3(-0.55, 1.4, 0)
        sack.scale = SCNVector3(0.9, 1.05, 1)
        sleigh.addChildNode(sack)
        let gifts = makeGifts(scale: 0.28)
        gifts.position = SCNVector3(-0.6, 1.72, -0.1)
        sleigh.addChildNode(gifts)

        let santa = makeSanta()
        santa.position = SCNVector3(0.05, 1.05, 0)
        sleigh.addChildNode(santa)
        group.addChildNode(sleigh)

        // Renos: 3 parejas + Rudolph al frente
        var reindeer: [(SCNNode, Float, Float)] = []
        for (i, x) in [Float(2.5), 4.0, 5.5].enumerated() {
            for sz: Float in [-0.45, 0.45] {
                let r = makeReindeer(lit: false)
                r.position = SCNVector3(x, 0.15, sz)
                group.addChildNode(r)
                gallop(r, offset: Double(i) * 0.08 + (sz > 0 ? 0.04 : 0))
                reindeer.append((r, x, sz))
            }
        }
        let rudy = makeReindeer(lit: false, rudolph: true)
        rudy.position = SCNVector3(7.0, 0.15, 0)
        group.addChildNode(rudy)
        gallop(rudy, offset: 0.3)

        // Arneses dorados y riendas
        for sz: Float in [-0.45, 0.45] {
            let line = SCNNode(geometry: RunnerNode.box(5.0, 0.025, 0.025, 0, gold))
            line.position = SCNVector3(3.4, 1.12, sz)
            group.addChildNode(line)
        }
        let lead = SCNNode(geometry: RunnerNode.box(1.6, 0.025, 0.025, 0, gold))
        lead.position = SCNVector3(6.2, 1.12, 0)
        group.addChildNode(lead)
        for sz: Float in [-0.3, 0.3] {
            let rein = SCNNode(geometry: RunnerNode.box(2.1, 0.02, 0.02, 0, Mat.pbr(UIColor(red: 0.35, green: 0.2, blue: 0.1, alpha: 1), roughness: 0.8)))
            rein.position = SCNVector3(1.55, 1.3, sz)
            rein.eulerAngles.z = -0.08
            group.addChildNode(rein)
        }
        let bar = SCNNode(geometry: RunnerNode.box(0.06, 0.06, 1.0, 0.02, gold))
        bar.position = SCNVector3(2.0, 1.12, 0)
        group.addChildNode(bar)

        // Estela mágica de estrellas doradas
        let trail = SCNParticleSystem()
        trail.particleImage = Tex.star
        trail.birthRate = 90
        trail.particleLifeSpan = 2.2
        trail.particleSize = 0.18
        trail.particleSizeVariation = 0.08
        trail.particleVelocity = 0.4
        trail.spreadingAngle = 180
        trail.particleColor = UIColor(red: 1, green: 0.85, blue: 0.35, alpha: 1)
        trail.particleColorVariation = SCNVector4(0.08, 0.3, 0, 0.3)
        trail.particleAngularVelocity = 120
        trail.acceleration = SCNVector3(0, -0.6, 0)
        trail.blendMode = .additive
        trail.isLightingEnabled = false
        trail.emitterShape = SCNSphere(radius: 0.4)
        let trailNode = SCNNode()
        trailNode.position = SCNVector3(-1.0, 0.4, 0)
        trailNode.addParticleSystem(trail)
        group.addChildNode(trailNode)

        // Rudolph ilumina un poco
        let glow = SCNLight()
        glow.type = .omni
        glow.color = UIColor(red: 1, green: 0.2, blue: 0.2, alpha: 1)
        glow.intensity = 400
        glow.attenuationEndDistance = 6
        let glowNode = SCNNode()
        glowNode.light = glow
        glowNode.position = SCNVector3(8.0, 1.5, 0)
        group.addChildNode(glowNode)
        return group
    }

    // MARK: - Muñeco de nieve
    static func makeSnowman() -> SCNNode {
        let root = SCNNode()
        let snow = Xmas.snowPlain
        let coal = Mat.pbr(UIColor(white: 0.05, alpha: 1), roughness: 0.6)
        let carrot = Mat.pbr(UIColor(red: 1, green: 0.45, blue: 0.05, alpha: 1), roughness: 0.6)
        let scarfM = Mat.pbr(UIColor(red: 0.85, green: 0.1, blue: 0.15, alpha: 1), roughness: 0.9)
        let wood = Mat.pbr(UIColor(red: 0.35, green: 0.22, blue: 0.12, alpha: 1), roughness: 0.9)

        let parts: [(CGFloat, Float)] = [(0.5, 0.45), (0.36, 1.12), (0.26, 1.6)]
        for (r, y) in parts {
            let s = SCNNode(geometry: RunnerNode.sphere(r, snow))
            s.position = SCNVector3(0, y, 0)
            root.addChildNode(s)
        }
        for i in 0..<3 {
            let b = SCNNode(geometry: RunnerNode.sphere(0.04, coal))
            b.position = SCNVector3(0, 0.95 + Float(i) * 0.15, -0.34 + Float(i) * 0.02)
            root.addChildNode(b)
        }
        for sx: Float in [-0.09, 0.09] {
            let e = SCNNode(geometry: RunnerNode.sphere(0.035, coal))
            e.position = SCNVector3(sx, 1.68, -0.22)
            root.addChildNode(e)
        }
        for i in 0..<5 {
            let a = Float(i - 2) * 0.25
            let m = SCNNode(geometry: RunnerNode.sphere(0.02, coal))
            m.position = SCNVector3(sin(a) * 0.12, 1.5 + abs(Float(i - 2)) * 0.025, -0.235)
            root.addChildNode(m)
        }
        let nose = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.045, height: 0.25))
        nose.geometry?.materials = [carrot]
        nose.eulerAngles.x = -.pi / 2
        nose.position = SCNVector3(0, 1.6, -0.35)
        root.addChildNode(nose)
        let scarf = SCNNode(geometry: SCNTorus(ringRadius: 0.24, pipeRadius: 0.06))
        scarf.geometry?.materials = [scarfM]
        scarf.position = SCNVector3(0, 1.38, 0)
        root.addChildNode(scarf)
        let tail = SCNNode(geometry: RunnerNode.box(0.12, 0.35, 0.04, 0.02, scarfM))
        tail.position = SCNVector3(0.12, 1.2, -0.25)
        tail.eulerAngles.z = 0.2
        root.addChildNode(tail)
        let brim = SCNNode(geometry: RunnerNode.cylinder(0.26, 0.03, coal))
        brim.position = SCNVector3(0, 1.82, 0)
        root.addChildNode(brim)
        let top = SCNNode(geometry: RunnerNode.cylinder(0.17, 0.3, coal))
        top.position = SCNVector3(0, 1.98, 0)
        root.addChildNode(top)
        let band = SCNNode(geometry: RunnerNode.cylinder(0.172, 0.06, scarfM))
        band.position = SCNVector3(0, 1.87, 0)
        root.addChildNode(band)
        for sx: Float in [-1, 1] {
            let arm = SCNNode(geometry: RunnerNode.cylinder(0.025, 0.7, wood))
            arm.position = SCNVector3(sx * 0.6, 1.25, 0)
            arm.eulerAngles.z = sx * -1.0
            root.addChildNode(arm)
            let finger = SCNNode(geometry: RunnerNode.cylinder(0.015, 0.18, wood))
            finger.position = SCNVector3(sx * 0.86, 1.48, 0)
            finger.eulerAngles.z = sx * -0.3
            root.addChildNode(finger)
        }
        return root
    }

    // MARK: - Bastones de dulce
    static func makeCandyCanes() -> SCNNode {
        let root = SCNNode()
        let m = Mat.pbr(Tex.stripes, roughness: 0.25)
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(1, 3, 1)
        for (i, x) in [Float(-0.5), 0.5].enumerated() {
            let cane = SCNNode()
            let stick = SCNNode(geometry: RunnerNode.cylinder(0.08, 1.8, m))
            stick.position = SCNVector3(0, 0.9, 0)
            cane.addChildNode(stick)
            // Gancho: arco de media vuelta hecho con esferas
            for k in 0...14 {
                let th = Float(k) / 14 * .pi
                let seg = SCNNode(geometry: RunnerNode.sphere(0.08, m))
                seg.position = SCNVector3(0.25 - 0.25 * cos(th), 1.8 + 0.25 * sin(th), 0)
                cane.addChildNode(seg)
            }
            cane.position = SCNVector3(x, 0, 0)
            cane.eulerAngles.y = i == 0 ? 0 : .pi
            root.addChildNode(cane)
        }
        let bow = SCNNode(geometry: RunnerNode.sphere(0.12, Mat.pbr(UIColor(red: 0.1, green: 0.55, blue: 0.25, alpha: 1), roughness: 0.4)))
        bow.position = SCNVector3(0, 1.3, 0)
        bow.scale = SCNVector3(4, 1, 1)
        root.addChildNode(bow)
        return root
    }

    // MARK: - Guirnalda para los postes sobre las vías
    static func makeGarland(width: Float) -> SCNNode {
        let root = SCNNode()
        let green = Mat.pbr(UIColor(red: 0.05, green: 0.32, blue: 0.15, alpha: 1), roughness: 0.9)
        let rope = SCNNode(geometry: RunnerNode.cylinder(0.08, CGFloat(width), green))
        rope.eulerAngles.z = .pi / 2
        rope.position = SCNVector3(0, -0.14, 0)
        root.addChildNode(rope)
        let count = Int(width / 0.45)
        for i in 0..<count {
            let x = -width / 2 + 0.2 + Float(i) * 0.45
            let b = bulb(i)
            b.position = SCNVector3(x, -0.26 - abs(sin(Float(i) * 0.7)) * 0.05, 0)
            root.addChildNode(b)
        }
        // Corona central con moño
        let wreath = SCNNode(geometry: SCNTorus(ringRadius: 0.38, pipeRadius: 0.12))
        wreath.geometry?.materials = [green]
        wreath.eulerAngles.x = .pi / 2
        wreath.position = SCNVector3(0, -0.6, 0)
        root.addChildNode(wreath)
        for i in 0..<10 {
            let a = Float(i) / 10 * .pi * 2
            let b = bulb(i + 3)
            b.position = SCNVector3(cos(a) * 0.38, -0.6 + sin(a) * 0.38, -0.12)
            root.addChildNode(b)
        }
        let bowM = Mat.pbr(UIColor(red: 0.85, green: 0.05, blue: 0.1, alpha: 1), roughness: 0.4)
        for sx: Float in [-1, 1] {
            let loop = SCNNode(geometry: RunnerNode.sphere(0.12, bowM))
            loop.scale = SCNVector3(1.4, 0.8, 0.5)
            loop.position = SCNVector3(sx * 0.13, -0.95, -0.1)
            root.addChildNode(loop)
        }
        return root
    }

    /// Fila de focos (10 m) para colgar en las fachadas.
    static func makeLightString() -> SCNNode {
        let root = SCNNode()
        let wire = SCNNode(geometry: RunnerNode.box(0.02, 0.02, 10, 0, Mat.pbr(UIColor(white: 0.1, alpha: 1), roughness: 0.6)))
        root.addChildNode(wire)
        for i in 0..<20 {
            let b = bulb(i)
            b.position = SCNVector3(0, -0.08 - abs(sin(Float(i) * 0.9)) * 0.06, -5 + 0.25 + Float(i) * 0.5)
            root.addChildNode(b)
        }
        return root
    }
}
