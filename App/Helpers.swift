import UIKit
import SceneKit

// MARK: - Generador aleatorio con semilla (todos los jugadores ven la misma pista)
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

// MARK: - Materiales PBR
enum Mat {
    static func pbr(_ contents: Any, roughness: CGFloat, metalness: CGFloat = 0) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = contents
        m.roughness.contents = NSNumber(value: Double(roughness))
        m.metalness.contents = NSNumber(value: Double(metalness))
        return m
    }
}

// MARK: - Texturas generadas por código (sin archivos externos)
enum Tex {
    static func image(_ size: CGSize, _ draw: (CGContext, CGSize) -> Void) -> UIImage {
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in draw(ctx.cgContext, size) }
    }

    static func noise(_ c: CGContext, _ s: CGSize, count: Int, range: ClosedRange<CGFloat>, alpha: CGFloat, maxSize: CGFloat) {
        var g = SystemRandomNumberGenerator()
        for _ in 0..<count {
            let v = CGFloat.random(in: range, using: &g)
            c.setFillColor(UIColor(white: v, alpha: alpha).cgColor)
            let r = CGFloat.random(in: 1...maxSize, using: &g)
            c.fill(CGRect(x: CGFloat.random(in: 0..<s.width, using: &g),
                          y: CGFloat.random(in: 0..<s.height, using: &g), width: r, height: r))
        }
    }

    static let horizon = UIColor(red: 0.96, green: 0.80, blue: 0.66, alpha: 1)

    static let sky: UIImage = Tex.image(CGSize(width: 1024, height: 512)) { c, s in
        let space = CGColorSpaceCreateDeviceRGB()
        let colors = [UIColor(red: 0.20, green: 0.40, blue: 0.78, alpha: 1).cgColor,
                      UIColor(red: 0.52, green: 0.68, blue: 0.90, alpha: 1).cgColor,
                      Tex.horizon.cgColor,
                      UIColor(red: 0.42, green: 0.38, blue: 0.36, alpha: 1).cgColor] as CFArray
        let locations: [CGFloat] = [0, 0.33, 0.5, 0.56]
        if let g = CGGradient(colorsSpace: space, colors: colors, locations: locations) {
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: s.height), options: [.drawsAfterEndLocation])
        }
        let sun = CGPoint(x: s.width * 0.62, y: s.height * 0.43)
        let glow = [UIColor(red: 1, green: 0.96, blue: 0.85, alpha: 1).cgColor,
                    UIColor(red: 1, green: 0.85, blue: 0.6, alpha: 0).cgColor] as CFArray
        let glowLocs: [CGFloat] = [0, 1]
        if let g = CGGradient(colorsSpace: space, colors: glow, locations: glowLocs) {
            c.drawRadialGradient(g, startCenter: sun, startRadius: 0, endCenter: sun, endRadius: 90, options: [])
        }
    }

    // Grava + durmientes de madera (9 m de ancho x 9 m de largo por mosaico)
    static let track: UIImage = Tex.image(CGSize(width: 512, height: 512)) { c, s in
        c.setFillColor(UIColor(red: 0.34, green: 0.31, blue: 0.28, alpha: 1).cgColor)
        c.fill(CGRect(origin: .zero, size: s))
        Tex.noise(c, s, count: 9000, range: 0.15...0.6, alpha: 0.85, maxSize: 3)
        let ppm = s.width / 9
        for lx in [-2.2, 0, 2.2] as [CGFloat] {
            let cx = (lx + 4.5) * ppm
            for i in 0..<10 {
                let y = CGFloat(i) * s.height / 10 + 8
                c.setFillColor(UIColor(red: 0.33, green: 0.24, blue: 0.17, alpha: 1).cgColor)
                c.fill(CGRect(x: cx - 1.2 * ppm, y: y, width: 2.4 * ppm, height: 0.26 * ppm))
                c.setFillColor(UIColor(red: 0.22, green: 0.16, blue: 0.11, alpha: 1).cgColor)
                c.fill(CGRect(x: cx - 1.2 * ppm, y: y + 0.2 * ppm, width: 2.4 * ppm, height: 0.06 * ppm))
            }
        }
    }

    static let concrete: UIImage = Tex.image(CGSize(width: 256, height: 256)) { c, s in
        c.setFillColor(UIColor(white: 0.58, alpha: 1).cgColor)
        c.fill(CGRect(origin: .zero, size: s))
        Tex.noise(c, s, count: 2500, range: 0.45...0.7, alpha: 0.6, maxSize: 2)
        c.setStrokeColor(UIColor(white: 0.4, alpha: 1).cgColor)
        c.setLineWidth(2)
        c.stroke(CGRect(x: 1, y: 1, width: s.width - 2, height: s.height - 2))
    }

    static func windows(lit: Bool) -> UIImage {
        image(CGSize(width: 256, height: 256)) { c, s in
            var g = SystemRandomNumberGenerator()
            if lit {
                c.setFillColor(UIColor.black.cgColor)
            } else {
                c.setFillColor(UIColor(red: 0.62, green: 0.57, blue: 0.52, alpha: 1).cgColor)
            }
            c.fill(CGRect(origin: .zero, size: s))
            if !lit { noise(c, s, count: 1500, range: 0.4...0.7, alpha: 0.35, maxSize: 2) }
            let n = 4
            let cw = s.width / CGFloat(n), rh = s.height / CGFloat(n)
            for i in 0..<n {
                for j in 0..<n {
                    let r = CGRect(x: CGFloat(i) * cw + cw * 0.18, y: CGFloat(j) * rh + rh * 0.2,
                                   width: cw * 0.64, height: rh * 0.58)
                    if lit {
                        if Int.random(in: 0..<10, using: &g) < 3 {
                            c.setFillColor(UIColor(red: 1, green: 0.78, blue: 0.45, alpha: 1).cgColor)
                            c.fill(r)
                        }
                    } else {
                        c.setFillColor(UIColor(red: 0.12, green: 0.16, blue: 0.22, alpha: 1).cgColor)
                        c.fill(r)
                        c.setFillColor(UIColor(white: 1, alpha: 0.12).cgColor)
                        c.fill(CGRect(x: r.minX, y: r.minY, width: r.width * 0.4, height: r.height))
                    }
                }
            }
        }
    }
    static let facade = Tex.windows(lit: false)
    static let facadeLit = Tex.windows(lit: true)

    static let stripes: UIImage = Tex.image(CGSize(width: 256, height: 64)) { c, s in
        c.setFillColor(UIColor.white.cgColor)
        c.fill(CGRect(origin: .zero, size: s))
        c.setFillColor(UIColor(red: 0.85, green: 0.1, blue: 0.08, alpha: 1).cgColor)
        var x: CGFloat = -64
        while x < s.width + 64 {
            c.beginPath()
            c.move(to: CGPoint(x: x, y: s.height))
            c.addLine(to: CGPoint(x: x + 32, y: s.height))
            c.addLine(to: CGPoint(x: x + 96, y: 0))
            c.addLine(to: CGPoint(x: x + 64, y: 0))
            c.closePath()
            c.fillPath()
            x += 64
        }
    }

    static let trainSide: UIImage = Tex.image(CGSize(width: 512, height: 192)) { c, s in
        c.setFillColor(UIColor(red: 0.80, green: 0.82, blue: 0.84, alpha: 1).cgColor)
        c.fill(CGRect(origin: .zero, size: s))
        Tex.noise(c, s, count: 800, range: 0.6...0.85, alpha: 0.25, maxSize: 2)
        c.setFillColor(UIColor(red: 0.05, green: 0.35, blue: 0.75, alpha: 1).cgColor)
        c.fill(CGRect(x: 0, y: s.height * 0.68, width: s.width, height: s.height * 0.1))
        c.setFillColor(UIColor(red: 0.95, green: 0.6, blue: 0.1, alpha: 1).cgColor)
        c.fill(CGRect(x: 0, y: s.height * 0.79, width: s.width, height: s.height * 0.03))
        for i in 0..<4 {
            let x = CGFloat(i) * s.width / 4
            c.setFillColor(UIColor(red: 0.08, green: 0.1, blue: 0.14, alpha: 1).cgColor)
            c.fill(CGRect(x: x + 18, y: s.height * 0.2, width: s.width / 4 - 70, height: s.height * 0.36))
            c.setFillColor(UIColor(red: 0.55, green: 0.57, blue: 0.6, alpha: 1).cgColor)
            c.fill(CGRect(x: x + s.width / 4 - 44, y: s.height * 0.12, width: 36, height: s.height * 0.8))
            c.setFillColor(UIColor(red: 0.1, green: 0.12, blue: 0.16, alpha: 1).cgColor)
            c.fill(CGRect(x: x + s.width / 4 - 40, y: s.height * 0.18, width: 28, height: s.height * 0.3))
        }
    }

    static let softDot: UIImage = Tex.image(CGSize(width: 64, height: 64)) { c, s in
        let colors = [UIColor.white.cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray
        let locs: [CGFloat] = [0, 1]
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locs) {
            let ctr = CGPoint(x: s.width / 2, y: s.height / 2)
            c.drawRadialGradient(g, startCenter: ctr, startRadius: 0, endCenter: ctr, endRadius: s.width / 2, options: [])
        }
    }

    static let star: UIImage = Tex.image(CGSize(width: 64, height: 64)) { c, s in
        let ctr = CGPoint(x: s.width / 2, y: s.height / 2)
        c.setFillColor(UIColor.white.cgColor)
        c.beginPath()
        for i in 0..<10 {
            let r: CGFloat = i % 2 == 0 ? 30 : 12
            let a = CGFloat(i) * .pi / 5 - .pi / 2
            let p = CGPoint(x: ctr.x + cos(a) * r, y: ctr.y + sin(a) * r)
            if i == 0 { c.move(to: p) } else { c.addLine(to: p) }
        }
        c.closePath()
        c.fillPath()
    }

    static let trainFront: UIImage = Tex.image(CGSize(width: 256, height: 384)) { c, s in
        c.setFillColor(UIColor(red: 0.85, green: 0.86, blue: 0.88, alpha: 1).cgColor)
        c.fill(CGRect(origin: .zero, size: s))
        c.setFillColor(UIColor(red: 0.06, green: 0.08, blue: 0.12, alpha: 1).cgColor)
        c.fill(CGRect(x: s.width * 0.1, y: s.height * 0.12, width: s.width * 0.8, height: s.height * 0.32))
        c.setFillColor(UIColor(red: 0.05, green: 0.35, blue: 0.75, alpha: 1).cgColor)
        c.fill(CGRect(x: 0, y: s.height * 0.68, width: s.width, height: s.height * 0.1))
        c.setFillColor(UIColor(red: 1, green: 0.95, blue: 0.7, alpha: 1).cgColor)
        c.fillEllipse(in: CGRect(x: s.width * 0.12, y: s.height * 0.52, width: 36, height: 36))
        c.fillEllipse(in: CGRect(x: s.width * 0.88 - 36, y: s.height * 0.52, width: 36, height: 36))
        c.setFillColor(UIColor(red: 0.2, green: 0.2, blue: 0.22, alpha: 1).cgColor)
        c.fill(CGRect(x: s.width * 0.3, y: s.height * 0.86, width: s.width * 0.4, height: s.height * 0.1))
    }
}
