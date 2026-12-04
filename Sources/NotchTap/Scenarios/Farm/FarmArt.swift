import AppKit

private func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

/// Season palette: sky, hills, ground and the big tree by the field.
private struct Palette {
    let skyTop: NSColor, skyBottom: NSColor, hillFar: NSColor, hillNear: NSColor
    let grass: NSColor, grassDark: NSColor, soil: NSColor, leaves: NSColor?, sun: NSColor
    static func of(_ s: Int) -> Palette {
        switch s {
        case 0: return Palette(skyTop: Art.rgb(0.20, 0.38, 0.66), skyBottom: Art.rgb(0.60, 0.74, 0.88),
                               hillFar: Art.rgb(0.52, 0.72, 0.52), hillNear: Art.rgb(0.42, 0.66, 0.36),
                               grass: Art.rgb(0.50, 0.75, 0.36), grassDark: Art.rgb(0.34, 0.58, 0.26),
                               soil: Art.rgb(0.47, 0.31, 0.19), leaves: Art.rgb(0.98, 0.70, 0.80), sun: Art.rgb(1, 0.96, 0.80))
        case 1: return Palette(skyTop: Art.rgb(0.12, 0.34, 0.68), skyBottom: Art.rgb(0.52, 0.72, 0.90),
                               hillFar: Art.rgb(0.46, 0.66, 0.40), hillNear: Art.rgb(0.38, 0.60, 0.26),
                               grass: Art.rgb(0.56, 0.73, 0.28), grassDark: Art.rgb(0.40, 0.56, 0.20),
                               soil: Art.rgb(0.52, 0.35, 0.20), leaves: Art.rgb(0.28, 0.56, 0.24), sun: Art.rgb(1, 0.95, 0.62))
        case 2: return Palette(skyTop: Art.rgb(0.26, 0.32, 0.52), skyBottom: Art.rgb(0.86, 0.64, 0.46),
                               hillFar: Art.rgb(0.78, 0.58, 0.34), hillNear: Art.rgb(0.66, 0.46, 0.22),
                               grass: Art.rgb(0.68, 0.62, 0.30), grassDark: Art.rgb(0.50, 0.44, 0.20),
                               soil: Art.rgb(0.44, 0.28, 0.17), leaves: Art.rgb(0.94, 0.50, 0.16), sun: Art.rgb(1, 0.86, 0.60))
        default: return Palette(skyTop: Art.rgb(0.26, 0.34, 0.50), skyBottom: Art.rgb(0.66, 0.73, 0.82),
                                hillFar: Art.rgb(0.86, 0.89, 0.94), hillNear: Art.rgb(0.93, 0.95, 0.98),
                                grass: Art.rgb(0.92, 0.94, 0.97), grassDark: Art.rgb(0.76, 0.81, 0.89),
                                soil: Art.rgb(0.42, 0.33, 0.28), leaves: nil, sun: Art.rgb(1, 0.97, 0.88))
        }
    }
}

private let skin = Art.rgb(0.96, 0.76, 0.60)
private let shirt = Art.rgb(0.82, 0.22, 0.20)
private let denim = Art.rgb(0.26, 0.40, 0.66)
private let straw = Art.rgb(0.95, 0.82, 0.48)
private let boot = Art.rgb(0.32, 0.20, 0.12)

enum FarmTool { case seeds, can, basket, wave, none }

extension FarmScenario {
    // MARK: Layout

    private var W: CGFloat { bounds.width }
    private var H: CGFloat { bounds.height }
    /// Horizon / fence line.
    private var gy: CGFloat { H - 44 }
    private var fieldL: CGFloat { 150 }
    private var fieldR: CGFloat { W - 205 }
    private var fs: CGFloat { 1.4 }     // farmer scale
    private var ts: CGFloat { 1.3 }     // tractor scale
    private var footY: CGFloat { H - 5 }
    var barnBase: CGFloat { gy + 4 }
    var crateX: CGFloat { W - 150 }
    private var barnX: CGFloat { W - 120 }

    private func rowY(_ i: Int) -> CGFloat { gy + 8 + CGFloat(i) * 11 }
    private func rowScale(_ i: Int) -> CGFloat { 1.0 + CGFloat(i) * 0.15 }
    private var activeRows: [Int] { rows == 1 ? [2] : rows == 2 ? [1, 2] : [0, 1, 2] }
    private func plantXs(_ row: Int) -> [CGFloat] {
        var xs: [CGFloat] = []
        var x = fieldL + 11 + CGFloat(row % 2) * 10
        while x < fieldR - 8 { xs.append(x); x += 21 }
        return xs
    }

    func cropColor(_ season: Int) -> NSColor {
        [Art.rgb(1, 0.55, 0.15), Art.rgb(1, 0.82, 0.15), Art.rgb(0.98, 0.52, 0.10), Art.rgb(0.50, 0.78, 0.40)][season % 4]
    }

    // MARK: Landscape

    private func drawLandscape(_ pal: Palette, sunny: Double = 0) {
        let top = dropTop - 1
        Art.vFill(NSBezierPath(rect: NSRect(x: 0, y: top, width: W, height: gy - top + 2)), pal.skyTop, pal.skyBottom)
        // sun
        let sun = P(W * 0.36, dropTop + 22)
        Art.glow(sun, radius: 56 + CGFloat(sunny) * 20, color: pal.sun.withAlphaComponent(0.45 + sunny * 0.2))
        Art.oval(sun, 8.5).fill(with: pal.sun)
        // drifting clouds
        for i in 0..<4 {
            let x = (hash01(i + 800) * W + CGFloat(t) * 2.5 * (0.6 + hash01(i + 801))).truncatingRemainder(dividingBy: W + 90) - 45
            let y = dropTop + 14 + hash01(i + 802) * 22
            for j in 0..<4 {
                Art.oval(P(x + CGFloat(j) * 7 - 10, y - (j == 1 || j == 2 ? 3 : 0)), 7, 5).fill(with: NSColor.white.withAlphaComponent(0.55))
            }
        }
        // hills
        var far: [NSPoint] = [P(-10, gy + 2)]
        for i in 0...8 { far.append(P(CGFloat(i) * W / 8, gy - 16 - hash01(i + 810) * 16)) }
        far.append(P(W + 10, gy + 2))
        let farPath = Art.smooth(far, closed: true, tension: 0.8)
        Art.vFill(farPath, Art.shade(pal.hillFar, 0.08), pal.hillFar)
        var near: [NSPoint] = [P(-10, gy + 3)]
        for i in 0...6 { near.append(P(CGFloat(i) * W / 6 + 30, gy - 6 - hash01(i + 820) * 10)) }
        near.append(P(W + 10, gy + 3))
        Art.vFill(Art.smooth(near, closed: true, tension: 0.8), Art.shade(pal.hillNear, 0.06), Art.shade(pal.hillNear, -0.08))
        // distant hedgerow trees
        for i in 0..<7 {
            let x = 20 + CGFloat(i) * 82 + hash01(i + 830) * 30, r = 7 + hash01(i + 831) * 5
            if (x > W - 140 && x < W - 30) || abs(x - (W - 168)) < 30 { continue }
            if let l = pal.leaves {
                let c = seasonIndex == 2 ? Art.shade(l, -0.1) : Art.shade(pal.hillNear, -0.18)
                Art.oval(P(x, gy - 5 - r * 0.6), r, r * 0.85).fill(with: c)
            } else {
                Art.line(Art.rgb(0.42, 0.36, 0.34, 0.8), 1.2, P(x, gy - 2), P(x, gy - 2 - r * 1.6))
                Art.line(Art.rgb(0.42, 0.36, 0.34, 0.8), 0.8, P(x, gy - 2 - r), P(x - r * 0.5, gy - 2 - r * 1.5))
                Art.line(Art.rgb(0.42, 0.36, 0.34, 0.8), 0.8, P(x, gy - 2 - r * 0.8), P(x + r * 0.5, gy - 2 - r * 1.3))
            }
        }
        // ground
        let ground = NSBezierPath(rect: NSRect(x: 0, y: gy, width: W, height: H - gy))
        Art.vFill(ground, pal.grass, pal.grassDark)
        // fence along the horizon
        let rail = seasonIndex == 3 ? Art.rgb(0.62, 0.50, 0.42) : Art.rgb(0.70, 0.54, 0.38)
        Art.line(rail, 1.6, P(0, gy - 9), P(W, gy - 9))
        Art.line(rail, 1.6, P(0, gy - 4), P(W, gy - 4))
        var fx: CGFloat = 6
        while fx < W {
            let post = Art.rr(NSRect(x: fx - 1.5, y: gy - 13, width: 3, height: 13), 1)
            Art.hFill(post, Art.shade(rail, 0.12), Art.shade(rail, -0.2))
            if seasonIndex == 3 { Art.oval(P(fx, gy - 13), 2, 1).fill(with: .white) }
            fx += 24
        }
        // grass tufts
        for i in 0..<46 {
            let x = hash01(i + 840) * W, y = gy + 3 + hash01(i + 841) * (H - gy - 4)
            if x > fieldL - 6 && x < fieldR + 6 && y > gy + 3 && y < gy + 33 { continue }
            let sway = CGFloat(sin(t * 1.4 + Double(i))) * 0.7
            let c = seasonIndex == 3 ? Art.rgb(0.80, 0.86, 0.94) : Art.shade(pal.grass, 0.18)
            Art.line(c, 0.8, P(x, y), P(x + sway - 1, y - 3.5))
            Art.line(c, 0.8, P(x + 1.5, y), P(x + sway + 1.5, y - 3))
        }
        drawTree(at: P(W - 168, gy + 3), pal)
        drawSilo(at: P(W - 46, barnBase))
        drawBarn()
    }

    private func drawTree(at b: NSPoint, _ pal: Palette) {
        Art.groundShadow(x: b.x, y: b.y, width: 34, alpha: 0.3)
        let trunk = Art.taper(b, P(b.x + 1, b.y - 28), 6, 3, bulge: 0.6)
        Art.hFill(trunk, Art.rgb(0.50, 0.34, 0.22), Art.rgb(0.34, 0.22, 0.14))
        Art.line(Art.rgb(0.42, 0.28, 0.18), 2, P(b.x + 1, b.y - 20), P(b.x - 10, b.y - 32))
        Art.line(Art.rgb(0.42, 0.28, 0.18), 1.8, P(b.x + 1, b.y - 24), P(b.x + 11, b.y - 35))
        guard let l = pal.leaves else {
            // bare winter branches with snow
            Art.line(Art.rgb(0.42, 0.28, 0.18), 1.2, P(b.x + 1, b.y - 28), P(b.x - 2, b.y - 42))
            Art.line(Art.rgb(0.42, 0.28, 0.18), 1, P(b.x - 10, b.y - 32), P(b.x - 16, b.y - 38))
            Art.line(Art.rgb(0.42, 0.28, 0.18), 1, P(b.x + 11, b.y - 35), P(b.x + 17, b.y - 40))
            for (x, y) in [(-10.0, -33.0), (11.0, -36.0), (-2.0, -42.0), (-15.0, -38.5)] as [(CGFloat, CGFloat)] {
                Art.oval(P(b.x + x, b.y + y), 2.6, 1.1).fill(with: .white)
            }
            return
        }
        let sway = CGFloat(sin(t * 0.9)) * 0.8
        let blobs: [(CGFloat, CGFloat, CGFloat)] = [(-12, -34, 11), (10, -37, 12), (0, -45, 12), (-4, -32, 10), (14, -29, 8), (-16, -27, 7)]
        for (i, bl) in blobs.enumerated() {
            let c = Art.shade(l, i % 2 == 0 ? -0.08 : 0.04)
            let o = Art.oval(P(b.x + bl.0 + sway * (1 + bl.1 / -40), b.y + bl.1), bl.2, bl.2 * 0.9)
            Art.lit(o, c, light: 0.18, dark: 0.18)
        }
        // blossoms / highlights
        for i in 0..<14 {
            let a = hash01(i + 860) * 2 * .pi, r = hash01(i + 861) * 16
            let p = P(b.x + cos(a) * r * 1.2 + sway, b.y - 36 + sin(a) * r * 0.7)
            let c: NSColor = seasonIndex == 0 ? .white : seasonIndex == 2 ? Art.rgb(1, 0.78, 0.3) : Art.shade(l, 0.25)
            Art.oval(p, 1.3).fill(with: c.withAlphaComponent(0.85))
        }
    }

    private func drawBarn() {
        let x0 = barnX, x1 = W - 56, base = barnBase, wall: CGFloat = 26, cx = (x0 + x1) / 2
        let red = Art.rgb(0.72, 0.18, 0.16), trim = Art.rgb(0.97, 0.94, 0.88)
        Art.groundShadow(x: cx, y: base + 1, width: 80, alpha: 0.35)
        let body = NSBezierPath(rect: NSRect(x: x0, y: base - wall, width: x1 - x0, height: wall))
        Art.hFill(body, Art.shade(red, 0.06), Art.shade(red, -0.22))
        Art.clipped(body) {
            var px = x0 + 4
            while px < x1 { Art.line(Art.shade(red, -0.2), 0.5, P(px, base - wall), P(px, base)); px += 4 }
        }
        // gambrel roof
        let roof = Art.roundedPoly([P(x0 - 4, base - wall + 1), P(x0 + 4, base - wall - 10), P(cx, base - wall - 16),
                                    P(x1 - 4, base - wall - 10), P(x1 + 4, base - wall + 1)], radius: 1.5)
        Art.vFill(roof, Art.rgb(0.40, 0.30, 0.30), Art.rgb(0.26, 0.18, 0.18))
        if seasonIndex == 3 {
            let snow = Art.roundedPoly([P(x0 - 3, base - wall - 1), P(x0 + 4, base - wall - 10), P(cx, base - wall - 16),
                                        P(x1 - 4, base - wall - 10), P(x1 + 3, base - wall - 1), P(x1 - 4, base - wall - 7),
                                        P(cx, base - wall - 12.5), P(x0 + 4, base - wall - 7)], radius: 1.5)
            snow.fill(with: .white)
        }
        // hayloft window
        let loft = Art.rr(NSRect(x: cx - 4.5, y: base - wall - 7, width: 9, height: 7), 1)
        loft.fill(with: Art.rgb(0.22, 0.12, 0.10))
        Art.oval(P(cx, base - wall - 1.5), 3.5, 1.4).fill(with: straw)
        trim.setStroke(); loft.lineWidth = 1; loft.stroke()
        // doors with X braces
        let dw: CGFloat = 20, dh: CGFloat = 17
        let door = NSRect(x: cx - dw / 2, y: base - dh, width: dw, height: dh)
        NSBezierPath(rect: door).fill(with: Art.shade(red, -0.12))
        for half in [door.minX, door.midX] {
            let r = NSRect(x: half, y: door.minY, width: dw / 2, height: dh)
            Art.line(trim, 1, P(r.minX, r.minY), P(r.maxX, r.maxY))
            Art.line(trim, 1, P(r.maxX, r.minY), P(r.minX, r.maxY))
            trim.setStroke(); let b = NSBezierPath(rect: r); b.lineWidth = 1.2; b.stroke()
        }
        // corner trim
        Art.line(trim, 1.6, P(x0 + 0.8, base), P(x0 + 0.8, base - wall))
        Art.line(trim, 1.6, P(x1 - 0.8, base), P(x1 - 0.8, base - wall))
        // hay bales
        for (i, dx) in [(-14.0), (-6.0)].enumerated() {
            let c = P(x0 + CGFloat(dx), base - 3.5 - (i == 1 ? 0 : 0))
            let bale = Art.rr(NSRect(x: c.x - 4.5, y: c.y - 3.5, width: 9, height: 7), 2.5)
            Art.lit(bale, straw, light: 0.12, dark: 0.18)
            Art.line(Art.shade(straw, -0.3), 0.6, P(c.x - 1.5, c.y - 3.5), P(c.x - 1.5, c.y + 3.5))
            Art.line(Art.shade(straw, -0.3), 0.6, P(c.x + 1.5, c.y - 3.5), P(c.x + 1.5, c.y + 3.5))
        }
    }

    private func drawSilo(at b: NSPoint) {
        let w: CGFloat = 16, h: CGFloat = 34
        let body = Art.rr(NSRect(x: b.x - w / 2, y: b.y - h, width: w, height: h), 1.5)
        Art.hFill(body, Art.rgb(0.80, 0.82, 0.84), Art.rgb(0.52, 0.55, 0.60))
        Art.clipped(body) {
            for i in 1..<6 { Art.line(Art.rgb(0.45, 0.48, 0.52, 0.6), 0.6, P(b.x - w / 2, b.y - CGFloat(i) * 6), P(b.x + w / 2, b.y - CGFloat(i) * 6)) }
        }
        let domeP = Art.oval(P(b.x, b.y - h), w / 2 + 0.5, 7)
        Art.clipped(NSBezierPath(rect: NSRect(x: b.x - w, y: b.y - h - 8, width: w * 2, height: 8))) {
            Art.lit(domeP, seasonIndex == 3 ? .white : Art.rgb(0.62, 0.30, 0.24), light: 0.2, dark: 0.2)
        }
    }

    // MARK: Crops

    /// One plant standing on `b`. `g` is growth 0…1 (0 = just sown).
    private func drawCrop(_ season: Int, at b: NSPoint, growth g: CGFloat, scale s: CGFloat, seed: Int) {
        let sway = CGFloat(sin(t * 1.6 + Double(seed) * 1.3)) * 0.8 * g
        Art.at(b, scale: s) {
            Art.oval(P(0, 0.5), 3 + g * 2.5, 1.2).fill(with: NSColor.black.withAlphaComponent(0.18))
            if g < 0.05 {   // a freshly sown seed mound
                Art.oval(P(0, -0.4), 2.6, 1.3).fill(with: Art.rgb(0.36, 0.24, 0.15))
                Art.oval(P(-0.4, -1), 0.6).fill(with: Art.rgb(0.93, 0.85, 0.62))
                return
            }
            let green = Art.rgb(0.32, 0.66, 0.26), lightG = Art.rgb(0.52, 0.80, 0.36)
            switch season {
            case 0:     // carrots: feathery tops, orange shoulder peeking out
                let h = 3 + 10 * g
                for k in -2...2 {
                    let a = CGFloat(k) * 0.32
                    let tip = P(sin(a) * h * 0.6 + sway, -cos(a) * h)
                    Art.line(k % 2 == 0 ? green : lightG, 0.9, P(0, -0.5), P(tip.x * 0.5, tip.y * 0.55), tip)
                    if g > 0.3 { for f in 1...3 { let q = CGFloat(f) / 4; Art.oval(P(tip.x * (0.4 + q * 0.6), tip.y * (0.4 + q * 0.6)), 1.1 * g).fill(with: lightG) } }
                }
                if g > 0.45 {
                    let k = (g - 0.45) / 0.55
                    let c = Art.oval(P(0, 0), 1.6 + k * 1.8, 1 + k * 1.2)
                    Art.lit(c, Art.rgb(1, 0.52, 0.12), light: 0.25, dark: 0.15)
                }
            case 1:     // sunflowers
                let h = 4 + 24 * g
                let top = P(sway * 2, -h)
                Art.line(Art.rgb(0.30, 0.56, 0.22), 1 + g * 0.8, P(0, 0), P(sway * 0.6, -h * 0.5), top)
                for (k, y) in [(-1.0, 0.35), (1.0, 0.55)] as [(CGFloat, CGFloat)] where g > 0.15 {
                    let lp = P(sway * y, -h * y)
                    Art.at(lp, rotate: k * 0.6) { Art.oval(P(k * 2.6 * g + k, 0), 2.8 * g + 1, 1.3 * g + 0.6).fill(with: k > 0 ? green : lightG) }
                }
                if g > 0.5 {
                    let k = (g - 0.5) / 0.5
                    let r = 1.5 + 4.2 * k
                    for i in 0..<12 {
                        let a = CGFloat(i) / 12 * 2 * .pi
                        Art.oval(P(top.x + cos(a) * r * 0.85, top.y + sin(a) * r * 0.85), r * 0.42, r * 0.42).fill(with: Art.rgb(1, 0.80, 0.12))
                    }
                    let center = Art.oval(top, r * 0.55)
                    Art.lit(center, Art.rgb(0.45, 0.28, 0.12), light: 0.15, dark: 0.2)
                } else {
                    Art.oval(top, 1.5 + g * 2).fill(with: green)
                }
            case 2:     // pumpkins on a vine
                for (k, dx) in [(-1.0, -4.0), (1.0, 4.5), (0, 0.5)] as [(CGFloat, CGFloat)] {
                    let lr = 1.2 + 3 * g
                    Art.oval(P(dx * g + sway * 0.4, -lr * 0.8 - (k == 0 ? 2.5 * g : 0)), lr, lr * 0.75).fill(with: k == 0 ? lightG : green)
                }
                if g > 0.3 {
                    let k = (g - 0.3) / 0.7
                    let rx = 1.5 + 5.2 * k, ry = 1.2 + 4 * k
                    let c = P(2 * k, -ry)
                    let pk = Art.oval(c, rx, ry)
                    let col = Art.mix(Art.rgb(0.55, 0.72, 0.25), Art.rgb(0.98, 0.52, 0.10), Double(min(1, k * 1.4)))
                    Art.lit(pk, col, light: 0.22, dark: 0.22)
                    Art.clipped(pk) {
                        for d in [-0.5, 0, 0.5] as [CGFloat] {
                            let ln = NSBezierPath(); ln.lineWidth = 0.5
                            ln.move(to: P(c.x + d * rx * 0.6, c.y - ry)); ln.curve(to: P(c.x + d * rx * 0.6, c.y + ry),
                                controlPoint1: P(c.x + d * rx * 1.1, c.y - ry * 0.3), controlPoint2: P(c.x + d * rx * 1.1, c.y + ry * 0.3))
                            Art.shade(col, -0.3).setStroke(); ln.stroke()
                        }
                    }
                    Art.line(Art.rgb(0.36, 0.30, 0.14), 1, P(c.x, c.y - ry + 0.5), P(c.x + 0.8, c.y - ry - 1.6))
                }
            default:    // cabbages with frost
                let r = 1.8 + 5.6 * g
                for i in 0..<5 {
                    let a = CGFloat(i) / 5 * 2 * .pi + 0.3
                    let leaf = Art.oval(P(cos(a) * r * 0.55, -r * 0.55 + sin(a) * r * 0.28), r * 0.62, r * 0.45)
                    Art.lit(leaf, Art.rgb(0.36, 0.60, 0.42), light: 0.1, dark: 0.15)
                }
                let head = Art.oval(P(0, -r * 0.7), r * 0.6, r * 0.55)
                Art.lit(head, Art.rgb(0.62, 0.84, 0.56), light: 0.25, dark: 0.12)
                if g > 0.3 {
                    Art.line(Art.rgb(0.40, 0.64, 0.40), 0.5, P(0, -r * 1.2), P(0, -r * 0.3))
                    for i in 0..<4 { Art.oval(P((hash01(seed * 7 + i) - 0.5) * r * 1.4, -r * 0.3 - hash01(seed * 7 + i + 3) * r * 0.9), 0.5).fill(with: .white) }
                }
            }
        }
    }

    /// A small harvested crop item, for crates and the basket.
    private func drawCropItem(_ season: Int, at c: NSPoint, r: CGFloat) {
        switch season {
        case 0:
            let body = Art.taper(P(c.x - r, c.y - r * 0.2), P(c.x + r * 1.1, c.y + r * 0.5), r * 0.9, r * 0.15)
            Art.lit(body, Art.rgb(1, 0.52, 0.12), light: 0.2, dark: 0.15)
            Art.line(Art.rgb(0.32, 0.66, 0.26), 0.8, P(c.x - r, c.y - r * 0.2), P(c.x - r * 1.6, c.y - r))
            Art.line(Art.rgb(0.42, 0.74, 0.30), 0.8, P(c.x - r, c.y - r * 0.2), P(c.x - r * 1.2, c.y - r * 1.2))
        case 1:
            for i in 0..<10 {
                let a = CGFloat(i) / 10 * 2 * .pi
                Art.oval(P(c.x + cos(a) * r * 0.8, c.y + sin(a) * r * 0.8), r * 0.4).fill(with: Art.rgb(1, 0.80, 0.12))
            }
            Art.oval(c, r * 0.55).fill(with: Art.rgb(0.42, 0.26, 0.12))
        case 2:
            let pk = Art.oval(c, r * 1.1, r * 0.85)
            Art.lit(pk, Art.rgb(0.98, 0.52, 0.10), light: 0.22, dark: 0.22)
            Art.line(Art.rgb(0.36, 0.30, 0.14), 0.9, P(c.x, c.y - r * 0.8), P(c.x + 0.6, c.y - r * 1.2))
        default:
            let h = Art.oval(c, r)
            Art.lit(h, Art.rgb(0.58, 0.82, 0.50), light: 0.2, dark: 0.2)
            Art.line(Art.rgb(0.36, 0.60, 0.36), 0.5, P(c.x, c.y - r * 0.8), P(c.x, c.y + r * 0.6))
        }
    }

    func drawCrate(at c: NSPoint, scale s: CGFloat, filled: Bool, season: Int) {
        Art.at(c, scale: s) {
            if filled {
                for (dx, dy) in [(-4.0, -5.0), (4.0, -5.0), (0.0, -6.5)] as [(CGFloat, CGFloat)] { drawCropItem(season, at: P(dx, dy), r: 3.2) }
            }
            let box = Art.rr(NSRect(x: -8, y: -5, width: 16, height: 10), 1.2)
            Art.lit(box, Art.rgb(0.80, 0.60, 0.36), light: 0.15, dark: 0.2)
            Art.line(Art.rgb(0.52, 0.36, 0.20), 0.7, P(-8, 0), P(8, 0))
            Art.line(Art.rgb(0.52, 0.36, 0.20), 0.7, P(-2.7, -5), P(-2.7, 5))
            Art.line(Art.rgb(0.52, 0.36, 0.20), 0.7, P(2.7, -5), P(2.7, 5))
        }
    }

    // MARK: Field

    /// growth(row, index, x) → nil (empty furrow), 0…1 growth, or -1 for harvested.
    private func drawField(_ pal: Palette, growth: (Int, Int, CGFloat) -> CGFloat?) {
        for row in 0..<3 {
            let y = rowY(row), s = rowScale(row)
            let active = activeRows.contains(row)
            let furrow = Art.rr(NSRect(x: fieldL, y: y - 3 * s, width: fieldR - fieldL, height: 5.5 * s), 2.5 * s)
            if active {
                Art.vFill(furrow, Art.shade(pal.soil, 0.12), Art.shade(pal.soil, -0.18))
                Art.clipped(furrow) {
                    for i in 0..<24 { Art.oval(P(fieldL + hash01(i + row * 40 + 900) * (fieldR - fieldL), y + (hash01(i + 950) - 0.5) * 4), 0.7).fill(with: Art.shade(pal.soil, -0.3)) }
                }
                if seasonIndex == 3 {
                    for i in 0..<18 { Art.oval(P(fieldL + hash01(i + row * 30 + 980) * (fieldR - fieldL), y - 2 * s), 1.6, 0.6).fill(with: NSColor.white.withAlphaComponent(0.8)) }
                }
            } else {
                Art.vFill(furrow, Art.shade(pal.grass, -0.04), Art.shade(pal.grassDark, -0.04))
            }
        }
        for row in 0..<3 where activeRows.contains(row) {
            let y = rowY(row), s = rowScale(row)
            for (i, x) in plantXs(row).enumerated() {
                guard let g = growth(row, i, x) else { continue }
                if g < 0 {   // harvested: a small dug-up hole
                    Art.oval(P(x, y), 2.6 * s, 1 * s).fill(with: Art.shade(pal.soil, -0.35))
                    continue
                }
                drawCrop(seasonIndex, at: P(x, y), growth: g, scale: s, seed: row * 50 + i)
            }
        }
    }

    // MARK: The farmer

    /// Farmer standing on `foot` facing +x (or left). `gait` animates the walk, `stride` its size.
    private func drawFarmer(at foot: NSPoint, facingLeft: Bool, gait: CGFloat, stride: CGFloat, tool: FarmTool,
                            toolK: CGFloat = 0, bend: CGFloat = 0) {
        Art.groundShadow(x: foot.x, y: foot.y, width: 18 * fs, alpha: 0.4)
        Art.at(foot, scale: fs, mirror: facingLeft) {
            let bob = abs(sin(gait)) * (stride > 0 ? 0.9 : 0) + CGFloat(sin(t * 2)) * 0.2
            let hip = P(0, -13 + bob + bend * 2)
            // legs
            for far in [true, false] {
                let ph = gait + (far ? .pi : 0)
                let fx = sin(ph) * stride, fy = -max(0, cos(ph)) * stride * 0.4
                let c = far ? Art.shade(denim, -0.25) : denim
                Art.limb(P(hip.x + (far ? -1 : 1), hip.y), P(fx + (far ? -1 : 1), fy - 1.5), l1: 6.6, l2: 6.6, bend: -1, width: 3.6, color: c)
                Art.rr(NSRect(x: fx + (far ? -1 : 1) - 2, y: fy - 2.6, width: 5.4, height: 2.8), 1.2).fill(with: far ? Art.shade(boot, -0.2) : boot)
            }
            let lean = bend * 4
            let neck = P(hip.x + 1 + lean, hip.y - 11 + bend * 2)
            // far arm (behind body)
            let farHand: NSPoint
            switch tool {
            case .seeds: farHand = P(neck.x - 1, hip.y - 1)
            case .basket: farHand = P(neck.x + 3, hip.y + 1)
            default: farHand = P(neck.x - 2, hip.y + 1)
            }
            Art.limb(P(neck.x - 1, neck.y + 2), farHand, l1: 5.6, l2: 5.6, bend: 1, width: 2.6, color: Art.shade(shirt, -0.25), end: 1.3)
            // torso: shirt + overalls
            let torso = Art.roundedPoly([P(hip.x - 4, hip.y + 1), P(neck.x - 4, neck.y), P(neck.x + 3.5, neck.y), P(hip.x + 4.5, hip.y + 1)], radius: 2)
            Art.lit(torso, shirt, light: 0.18, dark: 0.18)
            let bib = Art.roundedPoly([P(hip.x - 4, hip.y + 1.5), P(neck.x - 2.6, neck.y + 4.5), P(neck.x + 2.6, neck.y + 4.5), P(hip.x + 4.5, hip.y + 1.5)], radius: 1)
            Art.lit(bib, denim, light: 0.15, dark: 0.15)
            Art.line(denim, 1.1, P(neck.x - 2.4, neck.y + 4.6), P(neck.x - 2.8, neck.y + 0.5))
            Art.oval(P(neck.x + 1.6, neck.y + 5.2), 0.6).fill(with: Art.rgb(0.95, 0.80, 0.30))
            // head
            let head = P(neck.x + 1, neck.y - 4)
            Art.oval(P(head.x - 0.5, head.y + 3), 1.6).fill(with: Art.shade(skin, -0.1))
            let face = Art.oval(head, 4.2, 4.4)
            Art.lit(face, skin, light: 0.15, dark: 0.12)
            Art.oval(P(head.x + 3.8, head.y + 0.6), 1.2, 1).fill(with: Art.shade(skin, -0.08))
            Art.oval(P(head.x + 1.8, head.y - 0.4), 0.55, 0.7).fill(with: Art.rgb(0.15, 0.10, 0.08))
            Art.oval(P(head.x + 2.2, head.y + 1.8), 1, 0.6).fill(with: Art.rgb(0.95, 0.55, 0.50, 0.6))
            Art.oval(P(head.x - 2.5, head.y + 1.6), 1.2, 1.4).fill(with: Art.rgb(0.55, 0.34, 0.20))   // sideburn
            // straw hat
            Art.oval(P(head.x + 0.4, head.y - 2.6), 7.2, 1.7).fill(with: Art.shade(straw, -0.08))
            let crown = Art.rr(NSRect(x: head.x - 3.4, y: head.y - 7.4, width: 7.4, height: 5), 2)
            Art.lit(crown, straw, light: 0.15, dark: 0.15)
            NSBezierPath(rect: NSRect(x: head.x - 3.4, y: head.y - 4.2, width: 7.4, height: 1.3)).fill(with: shirt)
            // near arm and tool
            let shoulder = P(neck.x + 0.5, neck.y + 2)
            switch tool {
            case .seeds:
                let k = toolK   // 0…1 throw
                let hand = P(shoulder.x + 4 + k * 4, shoulder.y + 6 - k * 3)
                Art.limb(shoulder, hand, l1: 5.6, l2: 5.6, bend: 1, width: 2.8, color: shirt, end: 1.4)
                Art.oval(P(farHand.x - 0.5, farHand.y + 1.5), 2.6, 2.2).fill(with: Art.rgb(0.80, 0.70, 0.50))
            case .can:
                let tilt = toolK
                let hand = P(shoulder.x + 6, shoulder.y + 5)
                Art.limb(shoulder, hand, l1: 5.6, l2: 5.6, bend: 1, width: 2.8, color: shirt)
                Art.at(hand, rotate: tilt * 0.45) { drawCan() }
                skin.setFill(); Art.oval(hand, 1.4).fill()
            case .basket:
                let hand = P(shoulder.x + 4, shoulder.y + 8)
                Art.limb(shoulder, hand, l1: 5.6, l2: 5.6, bend: 1, width: 2.8, color: shirt, end: 1.4)
                drawBasket(at: P(hand.x + 1, hand.y + 4), fill: toolK)
            case .wave:
                let w = CGFloat(sin(t * 7)) * 2.2
                let hand = P(shoulder.x + 4 + w, shoulder.y - 9)
                Art.limb(shoulder, hand, l1: 5.6, l2: 5.6, bend: -1, width: 2.8, color: shirt, end: 1.5)
            case .none:
                Art.limb(shoulder, P(shoulder.x + 1.5, hip.y + 1), l1: 5.6, l2: 5.6, bend: 1, width: 2.8, color: shirt, end: 1.4)
            }
        }
    }

    /// Watering can, held at the handle (origin), spout pointing +x.
    private func drawCan() {
        let body = Art.rr(NSRect(x: -1, y: -2, width: 8, height: 7), 1.5)
        Art.lit(body, Art.rgb(0.40, 0.66, 0.58), light: 0.25, dark: 0.2)
        let spout = Art.taper(P(6, 2), P(12, -3.5), 1.8, 1.1)
        spout.fill(with: Art.rgb(0.34, 0.58, 0.50))
        Art.oval(P(12.4, -3.8), 1.6, 1).fill(with: Art.rgb(0.30, 0.50, 0.44))
        let handle = NSBezierPath(); handle.lineWidth = 1
        handle.appendArc(withCenter: P(3, -2), radius: 3, startAngle: 180, endAngle: 0, clockwise: false)
        Art.rgb(0.30, 0.50, 0.44).setStroke(); handle.stroke()
    }

    private func drawBasket(at c: NSPoint, fill k: CGFloat) {
        let n = Int((k * 4).rounded(.down))
        for i in 0..<min(4, n) {
            drawCropItem(seasonIndex, at: P(c.x - 3 + CGFloat(i % 2) * 5 + (i >= 2 ? 2 : 0), c.y - 3 - (i >= 2 ? 1.5 : 0)), r: 2.2)
        }
        let b = Art.roundedPoly([P(c.x - 6, c.y - 3), P(c.x + 6, c.y - 3), P(c.x + 4.5, c.y + 3), P(c.x - 4.5, c.y + 3)], radius: 1)
        Art.lit(b, Art.rgb(0.78, 0.58, 0.32), light: 0.15, dark: 0.2)
        Art.clipped(b) { for i in 0..<3 { Art.line(Art.rgb(0.55, 0.38, 0.18), 0.5, P(c.x - 6, c.y - 1.5 + CGFloat(i) * 2), P(c.x + 6, c.y - 1.5 + CGFloat(i) * 2)) } }
    }

    // MARK: Work (focus)

    private var span: CGFloat { fieldR - fieldL }

    /// Farmer position and direction for the current progress.
    private func farmerState() -> (x: CGFloat, left: Bool, speed: CGFloat) {
        let p = CGFloat(progress)
        switch stage {
        case .sow: return (fieldL + span * min(1, p / 0.15), false, 1)
        case .water:
            let mid = (fieldL + fieldR) / 2, half = span / 2 - 20
            return (mid + CGFloat(sin(t * 0.12)) * half, cos(t * 0.12) < 0, abs(CGFloat(cos(t * 0.12))))
        case .harvest: return (fieldR - span * min(1, (p - 0.8) / 0.2), true, 1)
        }
    }

    func drawFarmWork() {
        let pal = Palette.of(seasonIndex)
        drawLandscape(pal)
        let p = CGFloat(progress)
        let f = farmerState()
        let g = max(0, min(1, (p - 0.15) / 0.65))
        drawField(pal) { row, i, x in
            let jitter = hash01(row * 31 + i * 7 + 400) * 0.12
            switch self.stage {
            case .sow: return x < f.x - 3 ? 0 : nil
            case .water: return max(0, min(1, g * 1.12 - jitter))
            case .harvest: return x > f.x + 4 ? -1 : 1
            }
        }
        let walk = CGFloat(t) * 5
        switch stage {
        case .sow:
            let k = CGFloat(Art.keys(t * 0.7, [(0, [0]), (0.4, [0]), (0.55, [1]), (0.7, [0.2])])[0])
            drawFarmer(at: P(f.x, footY), facingLeft: false, gait: walk, stride: 2, tool: .seeds, toolK: k)
        case .water:
            drawFarmer(at: P(f.x, footY), facingLeft: f.left, gait: walk * 0.8, stride: 2.6 * f.speed, tool: .can, toolK: 1)
        case .harvest:
            let bend = CGFloat(Art.keys(t * 0.45, [(0, [0]), (0.3, [1]), (0.55, [1]), (0.75, [0])])[0])
            drawFarmer(at: P(f.x, footY), facingLeft: true, gait: walk, stride: 1.6 * (1 - bend), tool: .basket,
                       toolK: min(1, (p - 0.8) / 0.2) * 0.999 + 0.25, bend: bend)
        }
        drawWeatherOverlay()
    }

    func spawnWork(dt: Double) {
        let f = farmerState(), dir: CGFloat = f.left ? -1 : 1
        switch stage {
        case .sow:
            let u = (t * 0.7).truncatingRemainder(dividingBy: 1)
            if u > 0.48 && u < 0.62, Double.random(in: 0..<1) < 30 * dt {
                particles.add(Particle(x: f.x + dir * 9 * fs, y: footY - 19 * fs, vx: dir * .random(in: 10...30), vy: .random(in: -20...0),
                                       life: 1, color: Art.rgb(0.93, 0.85, 0.62), size: 1.4, gravity: 160, decay: 1.6))
            }
        case .water:
            // spout tip in world space (can held at the hand, tilted 0.45 rad)
            let hand = P(7.5, -24.5)
            let tip = P(hand.x + 12.4 * cos(0.45) + 3.8 * sin(0.45), hand.y + 12.4 * sin(0.45) - 3.8 * cos(0.45))
            if Double.random(in: 0..<1) < 40 * dt {
                particles.add(Particle(x: f.x + dir * tip.x * fs, y: footY + tip.y * fs, vx: dir * .random(in: 8...20), vy: .random(in: 0...10),
                                       life: 1, color: Art.rgb(0.55, 0.80, 1, 0.9), size: 1.5, gravity: 200, decay: 2.2))
            }
        case .harvest:
            if Double.random(in: 0..<1) < 3 * dt {
                particles.add(Particle(x: f.x - 8, y: rowY(2) - 2, vx: .random(in: -14...14), vy: .random(in: -30 ... -10),
                                       life: 1, color: Palette.of(seasonIndex).soil, size: 1.6, gravity: 160, decay: 1.8))
            }
        }
    }

    // MARK: Weather

    func spawnWeather(dt: Double) {
        let rate: Double = [5, 0, 4, 14][seasonIndex]
        guard rate > 0, Double.random(in: 0..<1) < rate * dt else { return }
        let x = CGFloat.random(in: -20...(W + 20)), y = dropTop + CGFloat.random(in: 0...30)
        switch seasonIndex {
        case 0:
            particles.add(Particle(x: x, y: y, vx: .random(in: 6...16), vy: .random(in: 8...16), life: 1,
                                   color: Art.rgb(1, 0.76, 0.86), size: 2, gravity: 2, decay: 0.16))
        case 2:
            let c = [Art.rgb(0.95, 0.52, 0.16), Art.rgb(0.86, 0.32, 0.12), Art.rgb(0.98, 0.76, 0.24)].randomElement()!
            particles.add(Particle(x: x, y: y, vx: .random(in: -14 ... -4), vy: .random(in: 10...18), life: 1,
                                   color: c, size: 2.4, gravity: 3, decay: 0.15))
        default:
            particles.add(Particle(x: x, y: y, vx: .random(in: -6...6), vy: .random(in: 10...20), life: 1,
                                   color: NSColor.white.withAlphaComponent(0.95), size: .random(in: 1.4...2.6), gravity: 1, decay: 0.14))
        }
    }

    /// Summer gets a warm heat haze; other seasons rely on the weather particles.
    private func drawWeatherOverlay() {
        if seasonIndex == 1 {
            Art.glow(P(W * 0.36, dropTop + 22), radius: 120, color: Art.rgb(1, 0.92, 0.6, 0.12))
        }
    }

    // MARK: Done

    func drawFarmDone() {
        let pal = Palette.of(seasonIndex)
        drawLandscape(pal, sunny: 0.5)
        drawField(pal) { _, _, _ in -1 }
        let n = phase == .goalDone ? Self.harvestsPerSeason : max(1, min(Self.harvestsPerSeason, harvests))
        for i in 0..<n {
            let x = crateX - CGFloat(i % 2) * 25 - CGFloat(i / 2) * 8, y = footY - 6.5 - CGFloat(i / 2) * 12
            drawCrate(at: P(x, y), scale: 1.3, filled: true, season: seasonIndex)
        }
        let hop = CGFloat(max(0, sin(t * 5))) * 2
        drawFarmer(at: P(crateX - 62, footY - hop), facingLeft: false, gait: 0, stride: 0, tool: .wave)
    }

    // MARK: Break: lemonade on the tractor

    private var tractorX: CGFloat { W - 158 }

    func drawFarmBreak() {
        let pal = Palette.of(seasonIndex)
        drawLandscape(pal, sunny: 1)
        drawField(pal) { _, _, _ in -1 }
        // a crate as a side table with the lemonade jug
        let tableX = tractorX - 58
        drawCrate(at: P(tableX, footY - 6.5), scale: 1.3, filled: false, season: seasonIndex)
        Art.at(P(tableX + 1, footY - 13), scale: 1.3) { drawJug(at: P(0, 0)) }
        drawTractor(at: P(tractorX, footY))
    }

    private func drawJug(at b: NSPoint) {
        let jug = Art.roundedPoly([P(b.x - 3.5, b.y), P(b.x - 4, b.y - 8), P(b.x - 2.5, b.y - 10), P(b.x + 3, b.y - 10), P(b.x + 4, b.y - 8), P(b.x + 3.5, b.y)], radius: 1.5)
        Art.clipped(jug) {
            NSBezierPath(rect: NSRect(x: b.x - 5, y: b.y - 7, width: 10, height: 7)).fill(with: Art.rgb(1, 0.90, 0.40, 0.9))
        }
        NSColor.white.withAlphaComponent(0.25).setFill(); jug.fill()
        NSColor.white.withAlphaComponent(0.8).setStroke(); jug.lineWidth = 0.7; jug.stroke()
        Art.oval(P(b.x - 1, b.y - 4.5), 1.6).fill(with: Art.rgb(0.98, 0.95, 0.5))
        let h = NSBezierPath(); h.lineWidth = 1
        h.appendArc(withCenter: P(b.x + 4.2, b.y - 5.5), radius: 2.4, startAngle: -90, endAngle: 90, clockwise: false)
        NSColor.white.withAlphaComponent(0.8).setStroke(); h.stroke()
    }

    /// Glass of lemonade, origin at its base.
    private func drawGlass() {
        let g = Art.roundedPoly([P(-2.2, 0), P(-2.8, -7), P(2.8, -7), P(2.2, 0)], radius: 0.6)
        Art.clipped(g) { NSBezierPath(rect: NSRect(x: -3, y: -5.6, width: 6, height: 6)).fill(with: Art.rgb(1, 0.90, 0.36)) }
        NSColor.white.withAlphaComponent(0.2).setFill(); g.fill()
        Art.rr(NSRect(x: -1.4, y: -5, width: 1.8, height: 1.8), 0.4).fill(with: NSColor.white.withAlphaComponent(0.7))
        NSColor.white.withAlphaComponent(0.85).setStroke(); g.lineWidth = 0.5; g.stroke()
        Art.line(Art.rgb(0.95, 0.35, 0.45), 0.7, P(0.6, -4), P(2.2, -10))
        let lemon = NSBezierPath()
        lemon.appendArc(withCenter: P(-2.6, -7), radius: 1.8, startAngle: 180, endAngle: 0, clockwise: false)
        lemon.fill(with: Art.rgb(0.98, 0.92, 0.3))
    }

    private func drawTractor(at b: NSPoint) {
        Art.groundShadow(x: b.x, y: b.y, width: 58 * ts, alpha: 0.45)
        let red = Art.rgb(0.80, 0.18, 0.14), dark = Art.rgb(0.16, 0.15, 0.15)
        let vib = CGFloat(sin(t * 40)) * 0.25
        // Local frame faces +x; the tractor faces left, so mirror it.
        Art.at(P(b.x, b.y + vib), scale: ts, mirror: true) {
            let rear = P(-10, -11), front = P(17, -6)
            // exhaust pipe
            Art.line(Art.rgb(0.30, 0.30, 0.32), 1.8, P(14, -17), P(14, -27))
            Art.oval(P(14, -27.5), 1.4, 0.7).fill(with: Art.rgb(0.20, 0.20, 0.22))
            // chassis + hood
            let chassis = Art.rr(NSRect(x: -12, y: -15, width: 34, height: 6), 2)
            Art.lit(chassis, Art.shade(red, -0.15), light: 0.1, dark: 0.2)
            let hood = Art.roundedPoly([P(-1, -10), P(-1, -20), P(18, -19), P(23, -15), P(23, -10)], radius: 2)
            Art.lit(hood, red, light: 0.25, dark: 0.2)
            Art.gloss(hood, strength: 0.25)
            Art.clipped(hood) { for i in 0..<4 { Art.line(Art.shade(red, -0.3), 0.6, P(5 + CGFloat(i) * 3, -17), P(5 + CGFloat(i) * 3, -12)) } }
            Art.oval(P(22.5, -14), 1.3).fill(with: Art.rgb(1, 0.95, 0.70))   // headlight
            // seat + back
            Art.rr(NSRect(x: -16, y: -20, width: 10, height: 2.6), 1.2).fill(with: dark)
            Art.rr(NSRect(x: -16.5, y: -28, width: 2.6, height: 9), 1.2).fill(with: dark)
            // steering column and wheel
            Art.line(dark, 1.2, P(0, -18), P(-3, -25))
            Art.at(P(-3, -25.5), rotate: -0.5) { Art.oval(P(0, 0), 3.4, 1).fill(with: dark) }
            // wheels
            drawWheel(at: front, r: 6, spin: 0)
            // farmer sitting (drawn before the rear wheel and fender)
            drawSittingFarmer(seat: P(-11, -20), wheel: P(-3, -25.5))
            drawWheel(at: rear, r: 11, spin: 0)
            let fender = NSBezierPath()
            fender.appendArc(withCenter: rear, radius: 12.5, startAngle: 180, endAngle: 0, clockwise: false)
            fender.lineWidth = 2.6; red.setStroke(); fender.stroke()
        }
    }

    private func drawWheel(at c: NSPoint, r: CGFloat, spin: CGFloat) {
        let tire = Art.oval(c, r)
        Art.lit(tire, Art.rgb(0.18, 0.17, 0.17), light: 0.15, dark: 0.1)
        Art.clipped(tire) {
            for i in 0..<14 {
                let a = CGFloat(i) / 14 * 2 * .pi + spin
                Art.line(Art.rgb(0.10, 0.10, 0.10), 1, P(c.x + cos(a) * r * 0.8, c.y + sin(a) * r * 0.8), P(c.x + cos(a) * r * 1.1, c.y + sin(a) * r * 1.1))
            }
        }
        let hub = Art.oval(c, r * 0.5)
        Art.lit(hub, Art.rgb(0.96, 0.78, 0.18), light: 0.2, dark: 0.2)
        Art.oval(c, r * 0.16).fill(with: Art.rgb(0.55, 0.42, 0.10))
    }

    /// The farmer on the tractor seat, one hand on the wheel, sipping lemonade.
    private func drawSittingFarmer(seat: NSPoint, wheel: NSPoint) {
        let sip = CGFloat(Art.keys(t / 6, [(0, [0]), (0.32, [0]), (0.46, [1]), (0.68, [1]), (0.82, [0])])[0])
        let hip = P(seat.x + 1, seat.y - 1)
        // legs to the pedals
        for far in [true, false] {
            let c = far ? Art.shade(denim, -0.25) : denim
            let knee = P(hip.x + 7 + (far ? -0.6 : 0), hip.y - 1.5)
            Art.line(c, 3.6, hip, knee, P(knee.x + 1.5, hip.y + 8))
            Art.rr(NSRect(x: knee.x - 0.5, y: hip.y + 7, width: 5, height: 2.6), 1.2).fill(with: far ? Art.shade(boot, -0.2) : boot)
        }
        let lean = -sip * 1.5
        let neck = P(hip.x + 1 + lean, hip.y - 11)
        // arm on the wheel (far side)
        Art.limb(P(neck.x, neck.y + 2), P(wheel.x - 1, wheel.y + 0.5), l1: 5.4, l2: 5.4, bend: 1, width: 2.6, color: Art.shade(shirt, -0.25), end: 1.3)
        let torso = Art.roundedPoly([P(hip.x - 4, hip.y + 1), P(neck.x - 4, neck.y), P(neck.x + 3.5, neck.y), P(hip.x + 4.5, hip.y + 1)], radius: 2)
        Art.lit(torso, shirt, light: 0.18, dark: 0.18)
        let bib = Art.roundedPoly([P(hip.x - 4, hip.y + 1.5), P(neck.x - 2.6, neck.y + 4.5), P(neck.x + 2.6, neck.y + 4.5), P(hip.x + 4.5, hip.y + 1.5)], radius: 1)
        Art.lit(bib, denim, light: 0.15, dark: 0.15)
        // head, tilted back while sipping
        let head = P(neck.x + 1 - sip * 0.5, neck.y - 4)
        Art.at(head, rotate: -sip * 0.25) {
            Art.lit(Art.oval(P(0, 0), 4.2, 4.4), skin, light: 0.15, dark: 0.12)
            Art.oval(P(3.8, 0.6), 1.2, 1).fill(with: Art.shade(skin, -0.08))
            if sip > 0.6 {
                Art.line(Art.rgb(0.15, 0.10, 0.08), 0.6, P(1.2, -0.4), P(2.6, -0.4))   // eyes closed, enjoying it
            } else {
                Art.oval(P(1.8, -0.4), 0.55, 0.7).fill(with: Art.rgb(0.15, 0.10, 0.08))
            }
            Art.oval(P(2.2, 1.8), 1, 0.6).fill(with: Art.rgb(0.95, 0.55, 0.50, 0.6))
            Art.oval(P(-2.5, 1.6), 1.2, 1.4).fill(with: Art.rgb(0.55, 0.34, 0.20))
            Art.oval(P(0.4, -2.6), 7.2, 1.7).fill(with: Art.shade(straw, -0.08))
            Art.lit(Art.rr(NSRect(x: -3.4, y: -7.4, width: 7.4, height: 5), 2), straw, light: 0.15, dark: 0.15)
            NSBezierPath(rect: NSRect(x: -3.4, y: -4.2, width: 7.4, height: 1.3)).fill(with: shirt)
        }
        // near arm with the glass: resting on the knee → raised to the mouth
        let shoulder = P(neck.x + 0.5, neck.y + 2)
        let rest = P(hip.x + 7, hip.y - 4), mouth = P(head.x + 5.5, head.y + 8)
        let hand = P(Art.lerp(rest.x, mouth.x, Double(sip)), Art.lerp(rest.y, mouth.y, Double(sip)))
        Art.limb(shoulder, hand, l1: 5.6, l2: 5.6, bend: 1, width: 2.8, color: shirt)
        Art.at(P(hand.x + 0.5, hand.y + 3), rotate: -sip * 0.35) { drawGlass() }
        skin.setFill(); Art.oval(hand, 1.4).fill()
    }

    func spawnTractorSmoke(dt: Double) {
        guard Double.random(in: 0..<1) < 3 * dt else { return }
        // exhaust tip: local (14, -27.5) mirrored around tractorX
        particles.add(Particle(x: tractorX - 14 * ts, y: footY - 28.5 * ts, vx: .random(in: 2...8), vy: .random(in: -16 ... -8), life: 1,
                               color: Art.rgb(0.55, 0.55, 0.58, 0.55), size: 3, gravity: -2, decay: 0.5, soft: true, grow: 6))
    }

    // MARK: Preview & icon

    func drawFarmPreview(in r: NSRect) {
        let pal = Palette.of(seasonIndex)
        Art.vFill(NSBezierPath(rect: r), pal.skyTop, pal.skyBottom)
        Art.glow(P(r.minX + 18, r.minY + 12), radius: 22, color: pal.sun.withAlphaComponent(0.5))
        Art.oval(P(r.minX + 18, r.minY + 12), 4.5).fill(with: pal.sun)
        let gy = r.maxY - 16
        Art.vFill(NSBezierPath(rect: NSRect(x: r.minX, y: gy, width: r.width, height: r.maxY - gy)), pal.grass, pal.grassDark)
        // small barn
        let bx = r.maxX - 26
        NSBezierPath(rect: NSRect(x: bx - 9, y: gy - 12, width: 18, height: 12)).fill(with: Art.rgb(0.72, 0.18, 0.16))
        Art.roundedPoly([P(bx - 11, gy - 11), P(bx - 7, gy - 16), P(bx, gy - 19), P(bx + 7, gy - 16), P(bx + 11, gy - 11)], radius: 1)
            .fill(with: Art.rgb(0.32, 0.22, 0.22))
        NSBezierPath(rect: NSRect(x: bx - 3.5, y: gy - 7, width: 7, height: 7)).fill(with: Art.rgb(0.97, 0.94, 0.88))
        // growing row loop
        let g = CGFloat(min(1, (t * 0.2).truncatingRemainder(dividingBy: 1.25)))
        let fy = r.maxY - 7
        Art.rr(NSRect(x: r.minX + 8, y: fy - 2.5, width: r.width - 48, height: 5), 2.5).fill(with: pal.soil)
        var x = r.minX + 16
        var i = 0
        while x < r.maxX - 44 {
            drawCrop(seasonIndex, at: P(x, fy), growth: max(0.06, g), scale: 0.7, seed: i)
            x += 14; i += 1
        }
    }

    func drawSproutIcon(in r: NSRect) {
        let base = P(r.midX, r.maxY - 3)
        Art.oval(P(base.x, base.y + 0.5), 9, 3).fill(with: Art.rgb(0.47, 0.31, 0.19))
        let g = CGFloat(max(0.06, min(1, (progress - 0.1) / 0.75)))
        let s = seasonIndex == 1 ? r.height / 34 : r.height / 18
        drawCrop(seasonIndex, at: base, growth: g, scale: max(0.5, min(1.3, s)), seed: 3)
        if stage == .water {
            for i in 0..<3 {
                let k = (t * 1.2 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                Art.oval(P(r.minX + 4 + CGFloat(i) * 4, r.minY + 2 + CGFloat(k) * (r.height - 6)), 0.9, 1.3)
                    .fill(with: Art.rgb(0.55, 0.80, 1, 0.9 * (1 - k)))
            }
        }
    }
}
