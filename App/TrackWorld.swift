import SceneKit
import UIKit

/// Genera la vía infinita: trenes, barreras, monedas y la ciudad alrededor.
final class TrackWorld {
    enum Kind { case low, high, train, coin }

    final class Obstacle {
        let node: SCNNode
        let kind: Kind
        let lane: Int
        let start: Float
        let length: Float
        let y: Float
        var collected = false
        init(node: SCNNode, kind: Kind, lane: Int, start: Float, length: Float, y: Float = 0) {
            self.node = node; self.kind = kind; self.lane = lane
            self.start = start; self.length = length; self.y = y
        }
    }

    static let laneX: [Float] = [-2.2, 0, 2.2]
    static let segLen: Float = 60
    private let segCount = 5

    let root = SCNNode()
    private var rng = SeededRandom(seed: 1)
    private var deco = SystemRandomNumberGenerator()
    private var obstacles: [Obstacle] = []
    private var nextRow: Float = 40
    private var safeLane = 1
    private var blockedUntil: [Float] = [0, 0, 0]
    private var segments: [SCNNode] = []
    private var segStarts: [Float] = []

    private let lowProto = TrackWorld.makeLowBarrier()
    private let highProto = TrackWorld.makeHighBarrier()
    private let coinProto = TrackWorld.makeCoin()
    private var trainCache: [Int: SCNNode] = [:]

    init(parent: SCNNode) {
        parent.addChildNode(root)
        for i in 0..<segCount {
            let s = makeSegment()
            root.addChildNode(s)
            segments.append(s)
            segStarts.append(Float(i) * TrackWorld.segLen)
        }
    }

    // MARK: - Ciclo
    func reset(seed: UInt64) {
        for o in obstacles { o.node.removeFromParentNode() }
        obstacles.removeAll()
        rng = SeededRandom(seed: seed)
        nextRow = 40
        safeLane = 1
        blockedUntil = [0, 0, 0]
        for i in 0..<segCount {
            segStarts[i] = Float(i - 1) * TrackWorld.segLen
            place(i)
            decorate(segments[i])
        }
    }

    func update(playerDist d: Float) {
        while nextRow < d + 170 { spawnRow(at: nextRow) }
        obstacles.removeAll { o in
            if o.start + o.length < d - 15 {
                o.node.removeFromParentNode()
                return true
            }
            return false
        }
        for i in 0..<segCount where segStarts[i] + TrackWorld.segLen < d - 30 {
            segStarts[i] += TrackWorld.segLen * Float(segCount)
            place(i)
            decorate(segments[i])
        }
    }

    private func place(_ i: Int) {
        segments[i].position = SCNVector3(0, 0, -(segStarts[i] + TrackWorld.segLen / 2))
    }

    // MARK: - Colisiones
    func hitTest(x: Float, y: Float, from d0: Float, to d1: Float, sliding: Bool) -> Bool {
        for o in obstacles where o.kind != .coin {
            if abs(TrackWorld.laneX[o.lane] - x) > 0.95 { continue }
            if d1 + 0.3 < o.start || d0 - 0.3 > o.start + o.length { continue }
            switch o.kind {
            case .low: if y < 0.85 { return true }
            case .high: if !sliding || y > 0.4 { return true }
            case .train: if y < 3.3 { return true }
            case .coin: break
            }
        }
        return false
    }

    func collectCoins(x: Float, y: Float, from d0: Float, to d1: Float) -> Int {
        var n = 0
        for o in obstacles where o.kind == .coin && !o.collected {
            if abs(TrackWorld.laneX[o.lane] - x) > 1.0 { continue }
            if o.start < d0 - 0.7 || o.start > d1 + 0.7 { continue }
            if abs((y + 0.9) - o.y) > 1.3 { continue }
            o.collected = true
            o.node.removeAllActions()
            o.node.runAction(.sequence([
                .group([.moveBy(x: 0, y: 1.2, z: 0, duration: 0.2), .scale(to: 0.1, duration: 0.2)]),
                .hide()
            ]))
            n += 1
        }
        return n
    }

    // MARK: - Generación de obstáculos (determinista con la semilla)
    private func spawnRow(at d: Float) {
        let diff = min(1, d / 3000)
        var options = [safeLane]
        for nl in [safeLane - 1, safeLane + 1] where nl >= 0 && nl < 3 && blockedUntil[nl] <= d - 6 {
            options.append(nl)
        }
        safeLane = options[Int.random(in: 0..<options.count, using: &rng)]

        for l in 0..<3 {
            if blockedUntil[l] > d - 1 { continue }
            let r = Float.random(in: 0..<1, using: &rng)
            if l == safeLane {
                if r < 0.28 {
                    addBarrier(.low, lane: l, at: d)
                    if Float.random(in: 0..<1, using: &rng) < 0.5 { addCoins(lane: l, at: d - 5.2, arc: true) }
                } else if r < 0.5 {
                    addBarrier(.high, lane: l, at: d)
                } else if r < 0.85 {
                    addCoins(lane: l, at: d)
                }
            } else {
                let tc = 0.3 + 0.22 * diff
                if r < tc {
                    let lens: [Float] = [16, 24, 32]
                    let len = lens[Int.random(in: 0..<lens.count, using: &rng)]
                    addTrain(lane: l, at: d, length: len)
                    blockedUntil[l] = d + len
                } else if r < tc + 0.18 {
                    addBarrier(.low, lane: l, at: d)
                } else if r < tc + 0.32 {
                    addBarrier(.high, lane: l, at: d)
                } else if r < tc + 0.5 {
                    addCoins(lane: l, at: d)
                }
            }
        }
        let gap = max(12, 22 - 9 * diff) + Float.random(in: 0..<5, using: &rng)
        nextRow = d + gap
    }

    private func addBarrier(_ kind: Kind, lane: Int, at d: Float) {
        let n = (kind == .low ? lowProto : highProto).clone()
        n.position = SCNVector3(TrackWorld.laneX[lane], 0, -d)
        root.addChildNode(n)
        obstacles.append(Obstacle(node: n, kind: kind, lane: lane, start: d - 0.2, length: 0.4))
    }

    private func addCoins(lane: Int, at d: Float, count: Int = 5, arc: Bool = false) {
        for i in 0..<count {
            let n = coinProto.clone()
            let cd = d + Float(i) * 2.6
            var y: Float = 1.0
            if arc {
                let t = Float(i) / Float(count - 1)
                y = 1.0 + sin(t * .pi) * 1.6
            }
            n.position = SCNVector3(TrackWorld.laneX[lane], y, -cd)
            n.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 1.2)))
            root.addChildNode(n)
            obstacles.append(Obstacle(node: n, kind: .coin, lane: lane, start: cd, length: 0, y: y))
        }
    }

    private func addTrain(lane: Int, at d: Float, length: Float) {
        let key = Int(length)
        let proto: SCNNode
        if let cached = trainCache[key] {
            proto = cached
        } else {
            proto = TrackWorld.makeTrain(length: CGFloat(length))
            trainCache[key] = proto
        }
        let n = proto.clone()
        n.position = SCNVector3(TrackWorld.laneX[lane], 0, -(d + length / 2))
        root.addChildNode(n)
        obstacles.append(Obstacle(node: n, kind: .train, lane: lane, start: d, length: length))
    }

    // MARK: - Escenario
    private static let trackMat: SCNMaterial = {
        let m = Mat.pbr(Tex.track, roughness: 0.95)
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(1, TrackWorld.segLen / 9, 1)
        m.multiply.contents = UIColor(red: 0.86, green: 0.88, blue: 0.96, alpha: 1) // escarcha
        return m
    }()
    private static let concreteMat: SCNMaterial = Xmas.snowMaterial(scaleX: 10, scaleY: TrackWorld.segLen / 4)

    // Decoración navideña (prototipos fusionados para que rinda bien)
    private static let garlandProto = Xmas.makeGarland(width: 9.4).flattenedClone()
    private static let lightStringProto = Xmas.makeLightString().flattenedClone()
    private static let bigTreeProto = Xmas.makeTree(height: 5).flattenedClone()
    private static let smallTreeProto = Xmas.makeTree(height: 3.2).flattenedClone()
    private static let snowmanProto = Xmas.makeSnowman().flattenedClone()
    private static let giftsProto = Xmas.makeGifts(scale: 0.7).flattenedClone()
    private static let candyProto = Xmas.makeCandyCanes().flattenedClone()
    private static let reindeerProto: SCNNode = {
        let pair = SCNNode()
        let big = Xmas.makeReindeer(lit: true)
        pair.addChildNode(big)
        let small = Xmas.makeReindeer(lit: true)
        small.scale = SCNVector3(0.75, 0.75, 0.75)
        small.position = SCNVector3(-0.4, 0, 1.1)
        small.eulerAngles.y = 0.3
        pair.addChildNode(small)
        return pair.flattenedClone()
    }()
    private static let wallMat: SCNMaterial = Mat.pbr(UIColor(white: 0.66, alpha: 1), roughness: 0.85)
    private static let railMat: SCNMaterial = Mat.pbr(UIColor(red: 0.62, green: 0.6, blue: 0.6, alpha: 1), roughness: 0.3, metalness: 1)
    private static let poleMat: SCNMaterial = Mat.pbr(UIColor(red: 0.18, green: 0.26, blue: 0.22, alpha: 1), roughness: 0.5, metalness: 0.7)
    private static let wireMat: SCNMaterial = Mat.pbr(UIColor(white: 0.08, alpha: 1), roughness: 0.6)
    private static let tints: [UIColor] = [
        UIColor(red: 1.0, green: 0.92, blue: 0.85, alpha: 1), UIColor(red: 0.85, green: 0.62, blue: 0.5, alpha: 1),
        UIColor(red: 0.8, green: 0.85, blue: 0.95, alpha: 1), UIColor(red: 0.95, green: 0.85, blue: 0.6, alpha: 1),
        UIColor(red: 0.7, green: 0.7, blue: 0.72, alpha: 1), UIColor(red: 0.75, green: 0.5, blue: 0.45, alpha: 1)
    ]

    private func makeSegment() -> SCNNode {
        let seg = SCNNode()
        let L = TrackWorld.segLen
        let ground = SCNPlane(width: 9.2, height: CGFloat(L))
        ground.materials = [TrackWorld.trackMat]
        let gn = SCNNode(geometry: ground)
        gn.eulerAngles.x = -.pi / 2
        seg.addChildNode(gn)

        for sx: Float in [-1, 1] {
            let side = SCNPlane(width: 40, height: CGFloat(L))
            side.materials = [TrackWorld.concreteMat]
            let sn = SCNNode(geometry: side)
            sn.eulerAngles.x = -.pi / 2
            sn.position = SCNVector3(sx * 24.6, 0.6, 0)
            seg.addChildNode(sn)

            let wall = SCNNode(geometry: RunnerNode.box(0.5, 0.6, CGFloat(L), 0, TrackWorld.wallMat))
            wall.position = SCNVector3(sx * 4.85, 0.3, 0)
            seg.addChildNode(wall)
            let wallSnow = SCNNode(geometry: RunnerNode.box(0.6, 0.1, CGFloat(L), 0.04, Xmas.snowPlain))
            wallSnow.position = SCNVector3(sx * 4.85, 0.63, 0)
            seg.addChildNode(wallSnow)
        }

        for lx in TrackWorld.laneX {
            for o: Float in [-0.72, 0.72] {
                let rail = SCNNode(geometry: RunnerNode.box(0.1, 0.16, CGFloat(L), 0.02, TrackWorld.railMat))
                rail.position = SCNVector3(lx + o, 0.08, 0)
                seg.addChildNode(rail)
            }
            let wire = SCNNode(geometry: RunnerNode.box(0.03, 0.03, CGFloat(L), 0, TrackWorld.wireMat))
            wire.position = SCNVector3(lx, 5.7, 0)
            seg.addChildNode(wire)
        }

        for i in 0..<3 {
            let z = -L / 2 + 10 + Float(i) * 20
            for sx: Float in [-1, 1] {
                let pole = SCNNode(geometry: RunnerNode.cylinder(0.12, 6.4, TrackWorld.poleMat))
                pole.position = SCNVector3(sx * 4.85, 0.6 + 3.2, z)
                seg.addChildNode(pole)
            }
            let bar = SCNNode(geometry: RunnerNode.box(9.7, 0.16, 0.16, 0.02, TrackWorld.poleMat))
            bar.position = SCNVector3(0, 6.6, z)
            seg.addChildNode(bar)
            let barSnow = SCNNode(geometry: RunnerNode.box(9.7, 0.06, 0.2, 0.02, Xmas.snowPlain))
            barSnow.position = SCNVector3(0, 6.71, z)
            seg.addChildNode(barSnow)
            let garland = TrackWorld.garlandProto.clone()
            garland.position = SCNVector3(0, 6.6, z)
            seg.addChildNode(garland)
        }

        let holder = SCNNode()
        holder.name = "deco"
        seg.addChildNode(holder)
        return seg
    }

    private func decorate(_ seg: SCNNode) {
        guard let holder = seg.childNode(withName: "deco", recursively: false) else { return }
        holder.childNodes.forEach { $0.removeFromParentNode() }
        let half = TrackWorld.segLen / 2
        for sx: Float in [-1, 1] {
            // Edificios nevados con series de luces
            var z: Float = -half
            while z < half - 4 {
                let depth = Float.random(in: 10...18, using: &deco)
                let w = Float.random(in: 7...12, using: &deco)
                let h = Float.random(in: 8...24, using: &deco)
                let geo = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(depth), chamferRadius: 0)
                let m = Mat.pbr(Tex.facade, roughness: 0.85)
                let tr = SCNMatrix4MakeScale(depth / 6, h / 6, 1)
                m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
                m.diffuse.contentsTransform = tr
                m.emission.contents = Tex.facadeLit
                m.emission.wrapS = .repeat; m.emission.wrapT = .repeat
                m.emission.contentsTransform = tr
                m.emission.intensity = 1.1
                m.multiply.contents = TrackWorld.tints[Int.random(in: 0..<TrackWorld.tints.count, using: &deco)]
                geo.materials = [m]
                let n = SCNNode(geometry: geo)
                let off = Float.random(in: 0...3, using: &deco)
                let nearFace = sx * (9.5 + off)
                n.position = SCNVector3(nearFace + sx * w / 2, 0.6 + h / 2, z + depth / 2)
                holder.addChildNode(n)

                let roof = SCNNode(geometry: RunnerNode.box(CGFloat(w + 0.3), 0.4, CGFloat(depth + 0.3), 0.15, Xmas.snowPlain))
                roof.position = SCNVector3(0, h / 2 + 0.2, 0)
                n.addChildNode(roof)

                if Float.random(in: 0..<1, using: &deco) < 0.7 {
                    for level: Float in [h - 0.5, min(h - 0.5, 3.2)] {
                        let lights = TrackWorld.lightStringProto.clone()
                        lights.scale = SCNVector3(1, 1, depth / 10)
                        lights.position = SCNVector3(nearFace - sx * 0.06, 0.6 + level, z + depth / 2)
                        holder.addChildNode(lights)
                    }
                }
                z += depth + Float.random(in: 0.5...4, using: &deco)
            }

            // Árboles, renos, muñecos de nieve, regalos y bastones en la banqueta
            var dz: Float = -half + 4
            while dz < half - 2 {
                let r = Float.random(in: 0..<1, using: &deco)
                let item: SCNNode
                var x = sx * Float.random(in: 6.6...8.0, using: &deco)
                if r < 0.34 {
                    item = TrackWorld.bigTreeProto.clone()
                    x = sx * 7.7
                } else if r < 0.5 {
                    item = TrackWorld.smallTreeProto.clone()
                } else if r < 0.7 {
                    item = TrackWorld.reindeerProto.clone()
                    item.eulerAngles.y = sx < 0 ? -0.4 : .pi + 0.4 // mirando hacia las vías
                } else if r < 0.84 {
                    item = TrackWorld.snowmanProto.clone()
                    item.eulerAngles.y = sx < 0 ? -.pi / 2 : .pi / 2
                } else if r < 0.93 {
                    item = TrackWorld.giftsProto.clone()
                } else {
                    item = TrackWorld.candyProto.clone()
                    item.eulerAngles.y = .pi / 2
                }
                item.position = SCNVector3(x, 0.6, dz)
                holder.addChildNode(item)
                dz += Float.random(in: 11...16, using: &deco)
            }
        }
    }

    // MARK: - Prototipos
    private static func makeLowBarrier() -> SCNNode {
        let n = SCNNode()
        let stripe = Mat.pbr(Tex.stripes, roughness: 0.6)
        let metal = Mat.pbr(UIColor(white: 0.25, alpha: 1), roughness: 0.4, metalness: 0.8)
        let board = SCNNode(geometry: RunnerNode.box(1.9, 0.32, 0.1, 0.03, stripe))
        board.position = SCNVector3(0, 0.66, 0)
        n.addChildNode(board)
        for sx: Float in [-0.85, 0.85] {
            let leg = SCNNode(geometry: RunnerNode.box(0.08, 0.66, 0.08, 0.01, metal))
            leg.position = SCNVector3(sx, 0.33, 0)
            n.addChildNode(leg)
            let foot = SCNNode(geometry: RunnerNode.box(0.1, 0.04, 0.5, 0.01, metal))
            foot.position = SCNVector3(sx, 0.02, 0)
            n.addChildNode(foot)
        }
        return n
    }

    private static func makeHighBarrier() -> SCNNode {
        let n = SCNNode()
        let stripe = Mat.pbr(Tex.stripes, roughness: 0.6)
        let metal = Mat.pbr(UIColor(white: 0.25, alpha: 1), roughness: 0.4, metalness: 0.8)
        let board = SCNNode(geometry: RunnerNode.box(1.9, 0.6, 0.1, 0.03, stripe))
        board.position = SCNVector3(0, 1.85, 0)
        n.addChildNode(board)
        let lampM = Mat.pbr(UIColor.orange, roughness: 0.3)
        lampM.emission.contents = UIColor(red: 1, green: 0.55, blue: 0.1, alpha: 1)
        for sx: Float in [-0.9, 0.9] {
            let post = SCNNode(geometry: RunnerNode.box(0.1, 2.3, 0.1, 0.01, metal))
            post.position = SCNVector3(sx, 1.15, 0)
            n.addChildNode(post)
            let lampGeo = SCNSphere(radius: 0.08)
            lampGeo.materials = [lampM]
            let lamp = SCNNode(geometry: lampGeo)
            lamp.position = SCNVector3(sx, 2.36, 0)
            n.addChildNode(lamp)
        }
        return n
    }

    private static func makeCoin() -> SCNNode {
        let holder = SCNNode()
        let g = SCNCylinder(radius: 0.34, height: 0.07)
        g.radialSegmentCount = 32
        let m = Mat.pbr(UIColor(red: 1.0, green: 0.78, blue: 0.2, alpha: 1), roughness: 0.25, metalness: 1)
        m.emission.contents = UIColor(red: 0.45, green: 0.3, blue: 0.0, alpha: 1)
        g.materials = [m]
        let c = SCNNode(geometry: g)
        c.eulerAngles.x = .pi / 2
        c.castsShadow = false
        holder.addChildNode(c)
        return holder
    }

    private static func makeTrain(length: CGFloat) -> SCNNode {
        let root = SCNNode()
        let side = Mat.pbr(Tex.trainSide, roughness: 0.35, metalness: 0.6)
        side.diffuse.wrapS = .repeat
        side.diffuse.contentsTransform = SCNMatrix4MakeScale(Float(length / 8), 1, 1)
        let front = Mat.pbr(Tex.trainFront, roughness: 0.3, metalness: 0.5)
        let roof = Mat.pbr(UIColor(red: 0.95, green: 0.97, blue: 1, alpha: 1), roughness: 0.7) // nieve en el techo
        let body = SCNBox(width: 2.0, height: 3.0, length: length, chamferRadius: 0.18)
        body.materials = [front, side, front, side, roof, roof]
        let bn = SCNNode(geometry: body)
        bn.position = SCNVector3(0, 1.85, 0)
        root.addChildNode(bn)

        let dark = Mat.pbr(UIColor(white: 0.12, alpha: 1), roughness: 0.6, metalness: 0.5)
        let under = SCNNode(geometry: RunnerNode.box(1.7, 0.4, length - 1, 0.05, dark))
        under.position = SCNVector3(0, 0.3, 0)
        root.addChildNode(under)
        for zf: CGFloat in [-0.35, 0.35] {
            for sx: Float in [-0.72, 0.72] {
                let wheel = SCNNode(geometry: RunnerNode.cylinder(0.24, 0.12, dark))
                wheel.eulerAngles.z = .pi / 2
                wheel.position = SCNVector3(sx, 0.26, Float(length * zf))
                root.addChildNode(wheel)
            }
        }
        return root
    }
}
