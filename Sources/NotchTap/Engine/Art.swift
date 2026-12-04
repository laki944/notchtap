import AppKit

/// Shared illustration toolkit for scenario art: gradients, soft light and shadow,
/// rounded shapes, smooth curves, simple skeletons and keyframed motion.
/// Coordinates are flipped (y grows downward), like the rest of the panel.
enum Art {
    static var ctx: CGContext? { NSGraphicsContext.current?.cgContext }

    // MARK: Color

    static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> NSColor {
        NSColor(calibratedRed: r, green: g, blue: b, alpha: a)
    }
    static func mix(_ a: NSColor, _ b: NSColor, _ k: Double) -> NSColor {
        a.blended(withFraction: CGFloat(max(0, min(1, k))), of: b) ?? a
    }
    static func shade(_ c: NSColor, _ k: Double) -> NSColor {
        k >= 0 ? mix(c, .white, k) : mix(c, .black, -k)
    }

    // MARK: Fills

    /// Vertical gradient, `top` at the smallest y.
    static func vFill(_ path: NSBezierPath, _ top: NSColor, _ bottom: NSColor) {
        NSGradient(starting: top, ending: bottom)?.draw(in: path, angle: 90)
    }
    static func vFill(_ path: NSBezierPath, stops: [(NSColor, CGFloat)]) {
        let g = NSGradient(colors: stops.map { $0.0 }, atLocations: stops.map { $0.1 }, colorSpace: .deviceRGB)
        g?.draw(in: path, angle: 90)
    }
    static func hFill(_ path: NSBezierPath, _ left: NSColor, _ right: NSColor) {
        NSGradient(starting: left, ending: right)?.draw(in: path, angle: 0)
    }
    /// A body color lit from above: lighter top, darker bottom.
    static func lit(_ path: NSBezierPath, _ c: NSColor, light: Double = 0.28, dark: Double = 0.3) {
        vFill(path, shade(c, light), shade(c, -dark))
    }

    /// Soft highlight on the upper part of a shape.
    static func gloss(_ path: NSBezierPath, strength: Double = 0.22) {
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        let b = path.bounds
        let r = NSRect(x: b.minX, y: b.minY, width: b.width, height: b.height * 0.5)
        vFill(NSBezierPath(rect: r), NSColor.white.withAlphaComponent(strength), NSColor.white.withAlphaComponent(0))
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Radial light or shadow that fades to nothing. `squash` < 1 flattens it into an ellipse.
    static func glow(_ c: NSPoint, radius: CGFloat, color: NSColor, squash: CGFloat = 1, core: CGFloat = 0) {
        guard let ctx, radius > 0 else { return }
        let cs = CGColorSpaceCreateDeviceRGB()
        let c0 = color.usingColorSpace(.deviceRGB) ?? color
        let clear = c0.withAlphaComponent(0)
        guard let g = CGGradient(colorsSpace: cs, colors: [c0.cgColor, c0.cgColor, clear.cgColor] as CFArray,
                                 locations: [0, max(0, min(0.95, core)), 1]) else { return }
        ctx.saveGState()
        ctx.translateBy(x: c.x, y: c.y)
        ctx.scaleBy(x: 1, y: squash)
        ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: radius, options: [])
        ctx.restoreGState()
    }

    /// Soft contact shadow under an object standing on the ground.
    static func groundShadow(x: CGFloat, y: CGFloat, width: CGFloat, alpha: Double = 0.55) {
        glow(NSPoint(x: x, y: y), radius: width / 2, color: NSColor.black.withAlphaComponent(alpha), squash: 0.16, core: 0.35)
    }

    /// Light beam: a fading trapezoid from `from` toward `to`.
    static func beam(from a: NSPoint, to b: NSPoint, startWidth w0: CGFloat, endWidth w1: CGFloat, color: NSColor) {
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(0.001, hypot(dx, dy))
        let nx = -dy / len, ny = dx / len
        let p = NSBezierPath()
        p.move(to: NSPoint(x: a.x + nx * w0 / 2, y: a.y + ny * w0 / 2))
        p.line(to: NSPoint(x: b.x + nx * w1 / 2, y: b.y + ny * w1 / 2))
        p.line(to: NSPoint(x: b.x - nx * w1 / 2, y: b.y - ny * w1 / 2))
        p.line(to: NSPoint(x: a.x - nx * w0 / 2, y: a.y - ny * w0 / 2))
        p.close()
        let angle = atan2(-dy, dx) * 180 / .pi   // NSGradient angles follow the unflipped convention
        NSGradient(starting: color, ending: color.withAlphaComponent(0))?.draw(in: p, angle: -angle)
    }

    // MARK: Shapes

    static func rr(_ r: NSRect, _ radius: CGFloat) -> NSBezierPath {
        let rad = min(radius, r.width / 2, r.height / 2)
        return NSBezierPath(roundedRect: r, xRadius: rad, yRadius: rad)
    }
    static func oval(_ c: NSPoint, _ rx: CGFloat, _ ry: CGFloat? = nil) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: c.x - rx, y: c.y - (ry ?? rx), width: rx * 2, height: (ry ?? rx) * 2))
    }

    /// Closed polygon with every corner rounded. The rounding never exceeds half of
    /// either neighbouring edge, so short edges and sharp angles stay well-behaved.
    static func roundedPoly(_ pts: [NSPoint], radius: CGFloat) -> NSBezierPath {
        let p = NSBezierPath()
        let n = pts.count
        guard n > 2 else { return p }
        func cut(_ a: NSPoint, toward b: NSPoint, _ d: CGFloat) -> NSPoint {
            let len = hypot(b.x - a.x, b.y - a.y)
            guard len > 0.0001 else { return a }
            let k = min(d, len / 2) / len
            return NSPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
        }
        for i in 0..<n {
            let prev = pts[(i - 1 + n) % n], cur = pts[i], next = pts[(i + 1) % n]
            let a = cut(cur, toward: prev, radius), b = cut(cur, toward: next, radius)
            if i == 0 { p.move(to: a) } else { p.line(to: a) }
            // quadratic corner expressed as a cubic
            p.curve(to: b, controlPoint1: NSPoint(x: a.x + (cur.x - a.x) * 2 / 3, y: a.y + (cur.y - a.y) * 2 / 3),
                    controlPoint2: NSPoint(x: b.x + (cur.x - b.x) * 2 / 3, y: b.y + (cur.y - b.y) * 2 / 3))
        }
        p.close()
        return p
    }

    /// Smooth curve through points (Catmull-Rom).
    static func smooth(_ pts: [NSPoint], closed: Bool = false, tension: CGFloat = 1) -> NSBezierPath {
        let p = NSBezierPath()
        guard pts.count > 1 else { return p }
        p.move(to: pts[0])
        let n = pts.count
        let last = closed ? n : n - 1
        for i in 0..<last {
            let p0 = pts[closed ? (i - 1 + n) % n : max(0, i - 1)]
            let p1 = pts[i]
            let p2 = pts[(i + 1) % n]
            let p3 = pts[closed ? (i + 2) % n : min(n - 1, i + 2)]
            let k = tension / 6
            p.curve(to: p2,
                    controlPoint1: NSPoint(x: p1.x + (p2.x - p0.x) * k, y: p1.y + (p2.y - p0.y) * k),
                    controlPoint2: NSPoint(x: p2.x - (p3.x - p1.x) * k, y: p2.y - (p3.y - p1.y) * k))
        }
        if closed { p.close() }
        return p
    }

    /// A tapered limb or beam between two points.
    static func taper(_ a: NSPoint, _ b: NSPoint, _ w0: CGFloat, _ w1: CGFloat, bulge: CGFloat = 0) -> NSBezierPath {
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(0.001, hypot(dx, dy))
        let nx = -dy / len, ny = dx / len
        let m = NSPoint(x: (a.x + b.x) / 2 + nx * bulge, y: (a.y + b.y) / 2 + ny * bulge)
        let wm = (w0 + w1) / 4
        return smooth([NSPoint(x: a.x + nx * w0 / 2, y: a.y + ny * w0 / 2),
                       NSPoint(x: m.x + nx * wm, y: m.y + ny * wm),
                       NSPoint(x: b.x + nx * w1 / 2, y: b.y + ny * w1 / 2),
                       NSPoint(x: b.x - nx * w1 / 2, y: b.y - ny * w1 / 2),
                       NSPoint(x: m.x - nx * wm, y: m.y - ny * wm),
                       NSPoint(x: a.x - nx * w0 / 2, y: a.y - ny * w0 / 2)], closed: true, tension: 0.6)
    }

    static func line(_ c: NSColor, _ w: CGFloat, _ pts: NSPoint...) {
        guard pts.count > 1 else { return }
        let p = NSBezierPath()
        p.lineWidth = w; p.lineCapStyle = .round; p.lineJoinStyle = .round
        p.move(to: pts[0]); pts.dropFirst().forEach { p.line(to: $0) }
        c.setStroke(); p.stroke()
    }

    /// Two-bone limb: shoulder → elbow → hand (or hip → knee → foot), solved so the
    /// joint bends to the `bend` side (+1 / -1). Returns the joint.
    @discardableResult
    static func limb(_ a: NSPoint, _ b: NSPoint, l1: CGFloat, l2: CGFloat, bend: CGFloat,
                     width: CGFloat, color: NSColor, end: CGFloat = 0) -> NSPoint {
        let j = joint(a, b, l1: l1, l2: l2, bend: bend)
        line(color, width, a, j, b)
        if end > 0 { color.setFill(); oval(b, end).fill() }
        return j
    }
    static func joint(_ a: NSPoint, _ b: NSPoint, l1: CGFloat, l2: CGFloat, bend: CGFloat) -> NSPoint {
        let dx = b.x - a.x, dy = b.y - a.y
        let d = max(0.001, min(l1 + l2 - 0.001, hypot(dx, dy)))
        let cosA = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
        let ang = atan2(dy, dx) + bend * acos(max(-1, min(1, cosA)))
        return NSPoint(x: a.x + l1 * cos(ang), y: a.y + l1 * sin(ang))
    }

    // MARK: Transforms

    /// Draw `body` in a local frame: origin at `p`, uniform scale, optional mirror and rotation.
    static func at(_ p: NSPoint, scale s: CGFloat = 1, mirror: Bool = false, rotate: CGFloat = 0, _ body: () -> Void) {
        guard let ctx else { body(); return }
        ctx.saveGState()
        ctx.translateBy(x: p.x, y: p.y)
        if rotate != 0 { ctx.rotate(by: rotate) }
        ctx.scaleBy(x: mirror ? -s : s, y: s)
        body()
        ctx.restoreGState()
    }

    static func clipped(_ path: NSBezierPath, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        body()
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: Motion

    /// Interpolates keyframes (time 0…1, looping back to the first key) with smoothstep easing,
    /// so every motion accelerates and settles instead of moving linearly.
    static func keys(_ u: Double, _ k: [(Double, [Double])]) -> [Double] {
        let u = u - floor(u)
        var i = k.count - 1
        for j in 0..<k.count where k[j].0 <= u { i = j }
        let a = k[i]
        let b = i + 1 < k.count ? k[i + 1] : (1 + k[0].0, k[0].1)
        let span = max(0.0001, b.0 - a.0)
        let e = ease((u - a.0) / span)
        return zip(a.1, b.1).map { $0 + ($1 - $0) * e }
    }
    static func ease(_ x: Double) -> Double {
        let c = max(0, min(1, x))
        return c * c * c * (c * (c * 6 - 15) + 10)   // smootherstep
    }
    static func lerp(_ a: CGFloat, _ b: CGFloat, _ k: Double) -> CGFloat { a + (b - a) * CGFloat(k) }
}

extension NSBezierPath {
    func fill(with c: NSColor) { c.setFill(); fill() }
}
