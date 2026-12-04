import AppKit

private func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
private func add(_ a: NSPoint, _ b: NSPoint, _ k: CGFloat = 1) -> NSPoint { P(a.x + b.x * k, a.y + b.y * k) }

private enum RC {
    static let suit = Art.rgb(0.95, 0.95, 0.97)
    static let suitShade = Art.rgb(0.68, 0.70, 0.75)
    static let visor = Art.rgb(0.95, 0.70, 0.25)
    static let steel = Art.rgb(0.70, 0.73, 0.77)
    static let steelDark = Art.rgb(0.35, 0.37, 0.41)
    static let red = Art.rgb(0.92, 0.28, 0.22)
    static let redDark = Art.rgb(0.58, 0.12, 0.10)
    static let hud = Art.rgb(0.45, 0.85, 1)
}

/// The rocket's place on the transfer arc.
struct RocketPose {
    var pos: NSPoint
    var angle: CGFloat
    var throttle: CGFloat
    var scale: CGFloat
}

extension RocketScenario {
    // MARK: Flight geometry (y grows downward)

    private struct Geo {
        let earthC: NSPoint, earthR: CGFloat
        let planetC: NSPoint, planetR: CGFloat
        let p0: NSPoint, p1: NSPoint, p2: NSPoint, p3: NSPoint
        let out0: NSPoint, out3: NSPoint

        func at(_ u: CGFloat) -> NSPoint {
            let a = (1 - u) * (1 - u) * (1 - u), b = 3 * (1 - u) * (1 - u) * u, c = 3 * (1 - u) * u * u, d = u * u * u
            return P(a * p0.x + b * p1.x + c * p2.x + d * p3.x, a * p0.y + b * p1.y + c * p2.y + d * p3.y)
        }
        func tangent(_ u: CGFloat) -> NSPoint {
            let a = 3 * (1 - u) * (1 - u), b = 6 * (1 - u) * u, c = 3 * u * u
            return P(a * (p1.x - p0.x) + b * (p2.x - p1.x) + c * (p3.x - p2.x),
                     a * (p1.y - p0.y) + b * (p2.y - p1.y) + c * (p3.y - p2.y))
        }
    }

    private var geo: Geo {
        let w = bounds.width, h = bounds.height
        let earthC = P(-15, h + 60), earthR: CGFloat = 115
        let pr = dest.radius
        let lift: CGFloat = dest.name == "Saturn" ? 22 : max(0, 45 - pr) * 0.9
        let planetC = P(w - pr * 0.55 - (dest.name == "Saturn" ? 40 : 14), h + pr * 0.12 - lift)
        let a0: CGFloat = -0.95, a3: CGFloat = .pi + 0.8
        let out0 = P(cos(a0), sin(a0)), out3 = P(cos(a3), sin(a3))
        let p0 = add(earthC, out0, earthR), p3 = add(planetC, out3, pr)
        return Geo(earthC: earthC, earthR: earthR, planetC: planetC, planetR: pr,
                   p0: p0, p1: add(p0, out0, 62), p2: add(p3, out3, 62), p3: p3, out0: out0, out3: out3)
    }

    var rocketPose: RocketPose {
        let g = geo, p = progress
        let s: CGFloat = 0.85
        let u = CGFloat(p)
        var pos = g.at(u)
        let d = g.tangent(max(0.001, min(0.999, u)))
        var angle = atan2(d.y, d.x)
        // sits on the pad at the start, flips and lands tail-first at the end
        let lift = 1 - CGFloat(Art.ease(p / 0.05))
        pos = add(pos, g.out0, 12 * s * lift)
        if lift > 0 { angle = angle * (1 - lift) + atan2(g.out0.y, g.out0.x) * lift }
        let flip = CGFloat(Art.ease((p - 0.9) / 0.045))
        angle += .pi * flip
        pos = add(pos, g.out3, 12 * s * CGFloat(Art.ease((p - 0.9) / 0.1)))

        var th: CGFloat
        switch stage {
        case .liftoff: th = 1
        case .orbit: th = 0.75
        case .cruise:
            let burn = Art.keys(t / 11, [(0, [0]), (0.8, [0]), (0.84, [1]), (0.92, [1]), (0.96, [0])])[0]
            th = 0.14 + 0.5 * CGFloat(burn)
        case .approach: th = flip < 0.95 ? 0.1 : 0.9
        case .landing: th = 0.75 - 0.45 * CGFloat((p - 0.96) / 0.04)
        }
        return RocketPose(pos: pos, angle: angle, throttle: th, scale: s)
    }

    // MARK: Focus: the flight

    func drawFlight() {
        let w = bounds.width, h = bounds.height, g = geo, p = progress
        drawSpace(in: NSRect(x: 0, y: dropTop - 1, width: w, height: h - dropTop + 1), drift: CGFloat(p) * 30)
        Art.glow(P(0, dropTop), radius: 160, color: Art.rgb(1, 0.85, 0.6, 0.07))

        // transfer arc: flown part glows, the rest is dotted
        let u = CGFloat(p)
        let done = NSBezierPath(), todo = NSBezierPath()
        let n = 90
        for i in 0...n {
            let k = CGFloat(i) / CGFloat(n)
            let pt = g.at(k)
            if k <= u { i == 0 ? done.move(to: pt) : done.line(to: pt) }
            if k >= u { todo.isEmpty ? todo.move(to: pt) : todo.line(to: pt) }
        }
        todo.setLineDash([2, 4], count: 2, phase: CGFloat(-t * 6))
        todo.lineWidth = 1; NSColor.white.withAlphaComponent(0.22).setStroke(); todo.stroke()
        if !done.isEmpty {
            done.lineCapStyle = .round
            done.lineWidth = 3.5; Art.rgb(1, 0.6, 0.3, 0.08).setStroke(); done.stroke()
            done.lineWidth = 1.1; Art.rgb(1, 0.7, 0.4, 0.45).setStroke(); done.stroke()
        }

        drawPlanet(dest, center: g.planetC, radius: g.planetR, small: false)
        drawEarth(center: g.earthC, radius: g.earthR, small: false)
        if p < 0.12 { drawLaunchTower(at: g.p0, out: g.out0, alpha: 1 - p / 0.12) }

        let pose = rocketPose
        drawRocket(at: pose.pos, angle: pose.angle, scale: pose.scale, throttle: pose.throttle)
        drawHUD()
        _ = h
    }

    private func drawHUD() {
        let cx = bounds.midX, y = dropTop + 11
        let label = RC.hud.withAlphaComponent(0.65)
        text("ALT", at: P(cx - 108, y), size: 8, weight: .bold, color: label)
        text(Self.km(altitude), at: P(cx - 64, y), size: 10, weight: .semibold, color: .white, mono: true)
        text("VEL", at: P(cx + 12, y), size: 8, weight: .bold, color: label)
        text(Self.kmh(speed), at: P(cx + 58, y), size: 10, weight: .semibold, color: .white, mono: true)

        // progress rail: Earth → destination
        let x0 = cx - 92, x1 = cx + 92, ry = dropTop + 25
        Art.line(NSColor.white.withAlphaComponent(0.15), 2, P(x0, ry), P(x1, ry))
        let xr = x0 + (x1 - x0) * CGFloat(progress)
        Art.line(Art.rgb(1, 0.65, 0.35, 0.9), 2, P(x0, ry), P(xr, ry))
        drawEarth(center: P(x0 - 8, ry), radius: 4, small: true)
        drawPlanet(dest, center: P(x1 + 8, ry), radius: 4, small: true)
        Art.glow(P(xr, ry), radius: 5, color: Art.rgb(1, 0.7, 0.4, 0.7))
        Art.oval(P(xr, ry), 1.6).fill(with: .white)
    }

    private func drawLaunchTower(at base: NSPoint, out: NSPoint, alpha: Double) {
        let side = P(-out.y, out.x)
        let b = add(base, side, 7), top = add(b, out, 22)
        let c = RC.steel.withAlphaComponent(alpha * 0.9)
        Art.line(c, 1.2, b, top)
        let b2 = add(base, side, 10), top2 = add(b2, out, 22)
        Art.line(c, 1.2, b2, top2)
        for i in 0..<5 {
            let k = CGFloat(i) / 5, k2 = CGFloat(i + 1) / 5
            Art.line(c.withAlphaComponent(alpha * 0.5), 0.6, add(b, out, 22 * k), add(b2, out, 22 * k2))
        }
        Art.line(c, 1, add(top, side, 0), add(top, side, -5))
        Art.oval(add(top2, out, 1.5), 1).fill(with: Art.rgb(1, 0.3, 0.3, alpha * (0.5 + 0.5 * sin(t * 4))))
    }

    /// Deep space: gradient, a faint Milky Way and twinkling stars that drift with progress.
    func drawSpace(in r: NSRect, drift: CGFloat) {
        Art.vFill(NSBezierPath(rect: r), Art.rgb(0.01, 0.01, 0.04), Art.rgb(0.03, 0.04, 0.10))
        for i in 0..<9 {
            let k = CGFloat(i) / 8
            Art.glow(P(r.minX + r.width * (0.15 + 0.75 * k), r.minY + r.height * (0.85 - 0.6 * k)), radius: 55,
                     color: Art.rgb(0.55, 0.5, 0.8, 0.035), squash: 0.45)
        }
        for i in 0..<120 {
            let depth = 0.3 + hash01(i * 7 + 3) * 0.7
            var x = hash01(i * 7 + 1) * r.width - drift * depth
            x = x.truncatingRemainder(dividingBy: r.width); if x < 0 { x += r.width }
            let y = r.minY + hash01(i * 7 + 2) * r.height
            let tw = 0.55 + 0.45 * sin(t * (1 + Double(hash01(i * 7 + 4)) * 3) + Double(i))
            let size = 0.35 + depth * 0.75
            let tint = Art.mix(Art.rgb(1, 1, 1), i % 5 == 0 ? Art.rgb(1, 0.8, 0.6) : Art.rgb(0.7, 0.8, 1), 0.4)
            if size > 0.9 { Art.glow(P(r.minX + x, y), radius: size * 3, color: tint.withAlphaComponent(0.25 * tw)) }
            Art.oval(P(r.minX + x, y), size).fill(with: tint.withAlphaComponent(Double(depth) * tw))
        }
    }

    // MARK: Worlds

    func drawEarth(center c: NSPoint, radius r: CGFloat, small: Bool) {
        Art.glow(c, radius: r * 1.12, color: Art.rgb(0.35, 0.65, 1, small ? 0.35 : 0.45), core: 0.9)
        let body = Art.oval(c, r)
        Art.vFill(body, Art.rgb(0.22, 0.52, 0.92), Art.rgb(0.05, 0.18, 0.48))
        Art.clipped(body) {
            let span = r * 2.6
            let spin = CGFloat(t) * (small ? 1.5 : 2.5)
            for i in 0..<(small ? 4 : 14) {
                var x = hash01(i * 5 + 11) * span + spin
                x = x.truncatingRemainder(dividingBy: span) - span / 2
                let y = small ? (hash01(i * 5 + 12) * 1.6 - 0.8) * r : (-1 + hash01(i * 5 + 12) * 0.8) * r
                let size = r * (small ? 0.35 : 0.14 + 0.16 * hash01(i * 5 + 13))
                var pts: [NSPoint] = []
                for k in 0..<7 {
                    let a = CGFloat(k) / 7 * 2 * .pi
                    let rr = size * (0.6 + 0.5 * hash01(i * 31 + k))
                    pts.append(P(c.x + x + cos(a) * rr * 1.3, c.y + y + sin(a) * rr * 0.8))
                }
                let land = Art.smooth(pts, closed: true)
                let dry = hash01(i * 5 + 14) > 0.65
                Art.vFill(land, dry ? Art.rgb(0.72, 0.62, 0.40) : Art.rgb(0.32, 0.62, 0.30),
                          dry ? Art.rgb(0.55, 0.45, 0.28) : Art.rgb(0.20, 0.42, 0.20))
            }
            for i in 0..<(small ? 3 : 16) {
                var x = hash01(i * 3 + 70) * span + spin * 1.6
                x = x.truncatingRemainder(dividingBy: span) - span / 2
                let y = (-1 + hash01(i * 3 + 71) * (small ? 2 : 0.9)) * r
                Art.glow(P(c.x + x, c.y + y), radius: r * (small ? 0.3 : 0.12 + 0.1 * hash01(i * 3 + 72)),
                         color: NSColor.white.withAlphaComponent(0.55), squash: 0.4, core: 0.3)
            }
            Art.glow(P(c.x + r * 0.85, c.y + r * 0.35), radius: r * 1.1, color: Art.rgb(0, 0.02, 0.08, 0.6), core: 0.2)
            Art.glow(P(c.x - r * 0.35, c.y - r * 0.45), radius: r * 0.8, color: NSColor.white.withAlphaComponent(0.14))
        }
        let rim = Art.oval(c, r); rim.lineWidth = max(0.5, r * 0.02)
        Art.rgb(0.6, 0.85, 1, 0.5).setStroke(); rim.stroke()
    }

    func drawPlanet(_ d: Destination, center c: NSPoint, radius r: CGFloat, small: Bool) {
        let saturn = d.name == "Saturn"
        Art.glow(c, radius: r * 1.14, color: d.base.withAlphaComponent(0.22), core: 0.88)
        if saturn { drawRings(d, c, r, front: false) }
        let body = Art.oval(c, r)
        Art.vFill(body, d.light, d.dark)
        Art.clipped(body) {
            switch d.name {
            case "Moon":
                for i in 0..<4 {
                    Art.glow(P(c.x + (hash01(i + 40) - 0.5) * r * 1.2, c.y + (hash01(i + 50) - 0.5) * r * 1.2), radius: r * 0.35,
                             color: Art.rgb(0.3, 0.3, 0.34, 0.45), squash: 0.7, core: 0.3)
                }
                for i in 0..<(small ? 4 : 16) {
                    let cx = c.x + (hash01(i * 3 + 1) * 2 - 1) * r * 0.85, cy = c.y + (hash01(i * 3 + 2) * 2 - 1) * r * 0.85
                    guard hypot(cx - c.x, cy - c.y) < r * 0.9 else { continue }
                    let s = r * (0.05 + 0.11 * hash01(i * 3 + 3))
                    Art.oval(P(cx, cy), s).fill(with: Art.rgb(0.25, 0.25, 0.28, 0.35))
                    let rim = NSBezierPath()
                    rim.appendArc(withCenter: P(cx, cy), radius: s, startAngle: 20, endAngle: 160)
                    rim.lineWidth = max(0.4, s * 0.25); NSColor.white.withAlphaComponent(0.3).setStroke(); rim.stroke()
                }
            case "Venus":
                for i in 0..<6 {
                    let y0 = c.y - r + CGFloat(i) * r * 0.38
                    let wv = Art.smooth((0...6).map { k in
                        P(c.x - r + CGFloat(k) * r / 3, y0 + sin(CGFloat(k) * 1.3 + CGFloat(i) + CGFloat(t) * 0.15) * r * 0.08) })
                    wv.lineWidth = r * 0.18
                    (i % 2 == 0 ? NSColor.white.withAlphaComponent(0.16) : Art.rgb(0.6, 0.4, 0.15, 0.18)).setStroke()
                    wv.stroke()
                }
            case "Mars":
                for i in 0..<5 {
                    Art.glow(P(c.x + (hash01(i + 60) - 0.5) * r * 1.4, c.y + (hash01(i + 70) - 0.3) * r), radius: r * 0.38,
                             color: Art.rgb(0.35, 0.12, 0.06, 0.5), squash: 0.6, core: 0.2)
                }
                if !small {
                    let canyon = Art.smooth([P(c.x - r * 0.6, c.y + r * 0.05), P(c.x - r * 0.1, c.y + r * 0.12), P(c.x + r * 0.4, c.y)])
                    canyon.lineWidth = r * 0.05; Art.rgb(0.3, 0.1, 0.05, 0.5).setStroke(); canyon.stroke()
                }
                Art.oval(P(c.x, c.y - r * 0.92), r * 0.38, r * 0.14).fill(with: NSColor.white.withAlphaComponent(0.85))
            case "Jupiter":
                let bands: [NSColor] = [Art.rgb(0.97, 0.92, 0.80), Art.rgb(0.70, 0.48, 0.30), Art.rgb(0.92, 0.80, 0.62),
                                        Art.rgb(0.80, 0.55, 0.36), Art.rgb(0.96, 0.90, 0.78), Art.rgb(0.66, 0.44, 0.28)]
                let n = small ? 6 : 12
                for i in 0..<n {
                    let y0 = c.y - r + CGFloat(i) * 2 * r / CGFloat(n), bh = 2 * r / CGFloat(n)
                    var top: [NSPoint] = [], bot: [NSPoint] = []
                    for k in 0...8 {
                        let x = c.x - r + CGFloat(k) * r / 4
                        let wob = sin(CGFloat(k) * 1.1 + CGFloat(i) * 2 + CGFloat(t) * 0.25) * bh * 0.15
                        top.append(P(x, y0 + wob)); bot.insert(P(x, y0 + bh + wob), at: 0)
                    }
                    let band = Art.smooth(top + bot, closed: true, tension: 0.5)
                    band.fill(with: bands[i % bands.count].withAlphaComponent(0.6))
                }
                let sx = c.x + r * 0.28 - CGFloat(t * 0.8).truncatingRemainder(dividingBy: r * 0.3)
                let spot = Art.oval(P(sx, c.y + r * 0.32), r * 0.22, r * 0.12)
                spot.fill(with: Art.rgb(0.80, 0.36, 0.22, 0.9))
                spot.lineWidth = max(0.4, r * 0.025); Art.rgb(1, 0.85, 0.72, 0.5).setStroke(); spot.stroke()
            case "Saturn":
                for i in 0..<(small ? 4 : 9) {
                    let n = small ? 4 : 9
                    let y0 = c.y - r + CGFloat(i) * 2 * r / CGFloat(n)
                    NSBezierPath(rect: NSRect(x: c.x - r, y: y0, width: 2 * r, height: 2 * r / CGFloat(n)))
                        .fill(with: (i % 2 == 0 ? Art.rgb(1, 0.95, 0.8) : Art.rgb(0.75, 0.62, 0.40)).withAlphaComponent(0.35))
                }
            default: break
            }
            Art.glow(P(c.x + r * 0.75, c.y + r * 0.65), radius: r * 1.5, color: Art.rgb(0, 0, 0.02, 0.7), core: 0.2)
            Art.glow(P(c.x - r * 0.4, c.y - r * 0.45), radius: r * 0.75, color: NSColor.white.withAlphaComponent(0.2))
        }
        if saturn { drawRings(d, c, r, front: true) }
    }

    private func drawRings(_ d: Destination, _ c: NSPoint, _ r: CGFloat, front: Bool) {
        Art.at(c, rotate: 0.32) {
            let clip = NSBezierPath(rect: NSRect(x: -3 * r, y: front ? 0 : -3 * r, width: 6 * r, height: 3 * r))
            Art.clipped(clip) {
                for (k, a) in [(1.3, 0.3), (1.45, 0.55), (1.6, 0.65), (1.71, 0.12), (1.82, 0.5), (1.98, 0.3)] as [(CGFloat, Double)] {
                    let ring = Art.oval(.zero, r * k, r * k * 0.24)
                    ring.lineWidth = r * 0.13
                    Art.mix(d.light, d.dark, 0.35).withAlphaComponent(a).setStroke()
                    ring.stroke()
                }
            }
        }
    }

    // MARK: The rocket

    /// Rocket in a local frame pointing along +x, about 26 pt long at scale 1.
    func drawRocket(at pos: NSPoint, angle: CGFloat, scale s: CGFloat, throttle th: CGFloat, legs: Bool = false) {
        Art.at(pos, scale: s, rotate: angle) {
            if th > 0.01 {
                let f = 1 + 0.12 * CGFloat(sin(t * 47)) + 0.08 * CGFloat(sin(t * 31 + 1))
                let len = (4 + 20 * th) * f
                Art.glow(P(-15 - len * 0.3, 0), radius: 8 + len * 0.6, color: Art.rgb(1, 0.55, 0.2, Double(0.5 * th)))
                Art.taper(P(-12.5, 0), P(-13 - len, 0), 7.2, 0.4).fill(with: Art.rgb(1, 0.45, 0.1, 0.85))
                Art.taper(P(-12.5, 0), P(-13 - len * 0.72, 0), 5.2, 0.3).fill(with: Art.rgb(1, 0.78, 0.3, 0.95))
                Art.taper(P(-12.5, 0), P(-13 - len * 0.4, 0), 3, 0.2).fill(with: Art.rgb(1, 1, 0.92))
            }
            if legs {
                for sgn in [-1, 1] as [CGFloat] {
                    Art.line(RC.steelDark, 1.2, P(-7, 4 * sgn), P(-16, 8.5 * sgn))
                    Art.line(RC.steel, 0.7, P(-10, 4.2 * sgn), P(-13, 6.5 * sgn))
                    Art.oval(P(-16.2, 8.5 * sgn), 0.9, 2.2).fill(with: RC.steel)
                }
            }
            for sgn in [-1, 1] as [CGFloat] {
                let fin = Art.roundedPoly([P(-12.5, 4.3 * sgn), P(-6.5, 4.3 * sgn), P(-11.8, 9.2 * sgn), P(-14.6, 9.6 * sgn)], radius: 1)
                Art.vFill(fin, sgn < 0 ? RC.red : RC.redDark, sgn < 0 ? RC.redDark : Art.shade(RC.redDark, -0.3))
            }
            let nozzle = Art.roundedPoly([P(-11, -2.8), P(-11, 2.8), P(-14.2, 3.7), P(-14.2, -3.7)], radius: 0.6)
            Art.vFill(nozzle, RC.steel, RC.steelDark)
            let body = NSBezierPath()
            body.move(to: P(-11.5, -4.6))
            body.line(to: P(4.5, -4.6))
            body.curve(to: P(13.5, 0), controlPoint1: P(9.5, -4.6), controlPoint2: P(12.5, -2.4))
            body.curve(to: P(4.5, 4.6), controlPoint1: P(12.5, 2.4), controlPoint2: P(9.5, 4.6))
            body.line(to: P(-11.5, 4.6))
            body.curve(to: P(-11.5, -4.6), controlPoint1: P(-12.6, 2), controlPoint2: P(-12.6, -2))
            Art.vFill(body, stops: [(Art.rgb(1, 1, 1), 0), (Art.rgb(0.93, 0.94, 0.96), 0.45), (Art.rgb(0.62, 0.65, 0.70), 1)])
            Art.clipped(body) {
                Art.vFill(NSBezierPath(rect: NSRect(x: 6.8, y: -5, width: 8, height: 10)), RC.red, RC.redDark)
                Art.vFill(NSBezierPath(rect: NSRect(x: -4.6, y: -5, width: 1.2, height: 10)), RC.red, RC.redDark)
                Art.line(NSColor.black.withAlphaComponent(0.12), 0.4, P(-3, -5), P(-3, 5))
                Art.line(NSColor.white.withAlphaComponent(0.6), 0.8, P(-10, -3.6), P(6, -3.6))
            }
            Art.oval(P(0.8, 0), 2.5).fill(with: RC.steelDark)
            Art.vFill(Art.oval(P(0.8, 0), 1.8), Art.rgb(0.6, 0.88, 1), Art.rgb(0.1, 0.28, 0.55))
            Art.oval(P(0.2, -0.7), 0.6, 0.45).fill(with: NSColor.white.withAlphaComponent(0.85))
        }
    }

    // MARK: Picker preview and notch icon

    func drawRocketPreview(in r: NSRect) {
        drawSpace(in: r, drift: CGFloat(t) * 3)
        let shown = Self.destinations[Int(t / 4) % Self.destinations.count]
        drawPlanet(shown, center: P(r.maxX - 10, r.maxY + 3), radius: shown.name == "Jupiter" ? 24 : 19, small: true)
        drawEarth(center: P(r.minX - 6, r.maxY + 24), radius: 40, small: true)
        let a = P(r.minX + 22, r.maxY - 12), b = P(r.maxX - 26, r.maxY - 12)
        let u = CGFloat((t / 4).truncatingRemainder(dividingBy: 1))
        let k = CGFloat(Art.ease(Double(u)))
        let pos = P(a.x + (b.x - a.x) * k, a.y - sin(.pi * k) * 22)
        let dx = b.x - a.x, dy = -cos(.pi * k) * 22 * .pi
        let path = NSBezierPath()
        for i in 0...30 {
            let q = CGFloat(i) / 30
            let pt = P(a.x + (b.x - a.x) * q, a.y - sin(.pi * q) * 22)
            i == 0 ? path.move(to: pt) : path.line(to: pt)
        }
        path.setLineDash([1.5, 3], count: 2, phase: 0)
        path.lineWidth = 0.8; NSColor.white.withAlphaComponent(0.25).setStroke(); path.stroke()
        drawRocket(at: pos, angle: atan2(dy, dx), scale: 0.55, throttle: 0.7)
    }

    /// Collapsed notch: the rocket climbing at an angle, flame and smoke trailing behind.
    func drawRocketIcon(in r: NSRect) {
        let angle: CGFloat = -0.6
        let dir = P(cos(angle), sin(angle)), perp = P(-dir.y, dir.x)
        let c = P(r.midX + 6, r.midY - 1)
        let s: CGFloat = 0.62
        Art.clipped(NSBezierPath(rect: r)) {
            // star streaks rushing past
            for i in 0..<7 {
                let k = CGFloat((t * 0.9 + Double(hash01(i * 3 + 1))).truncatingRemainder(dividingBy: 1))
                let base = P(r.minX + hash01(i * 3 + 2) * r.width, r.minY + hash01(i * 3 + 3) * r.height)
                let p0 = add(base, dir, 30 - k * 60)
                Art.line(NSColor.white.withAlphaComponent(0.35 * Double(sin(.pi * k))), 0.6, p0, add(p0, dir, -4))
            }
            // exhaust smoke
            let nozzle = add(c, dir, -14 * s)
            for i in 0..<6 {
                let k = CGFloat((t * 1.6 + Double(i) / 6).truncatingRemainder(dividingBy: 1))
                let pt = add(add(nozzle, dir, -(8 + k * 22)), perp, sin(k * 7 + CGFloat(i)) * 1.5 * k)
                Art.glow(pt, radius: 2 + k * 5, color: Art.mix(Art.rgb(1, 0.6, 0.3), Art.rgb(0.8, 0.8, 0.85), Double(min(1, k * 2)))
                    .withAlphaComponent(0.4 * Double(1 - k)))
            }
            drawRocket(at: c, angle: angle, scale: s, throttle: 0.85)
        }
    }

    // MARK: Exhaust and dust

    func spawnExhaust(dt: Double) {
        let pose = rocketPose
        let dir = P(cos(pose.angle), sin(pose.angle))
        let nozzle = add(pose.pos, dir, -14 * pose.scale)
        let th = Double(pose.throttle)
        if stage == .liftoff || stage == .orbit {
            if Double.random(in: 0..<1) < 40 * dt * th {
                particles.add(Particle(x: nozzle.x, y: nozzle.y, vx: -dir.x * 22 + .random(in: -8...8), vy: -dir.y * 22 + .random(in: -8...8),
                                       life: 2.4, color: NSColor(calibratedWhite: 0.85, alpha: 0.45), size: 3, gravity: 0,
                                       decay: 0.45, soft: true, grow: 9))
            }
        }
        if Double.random(in: 0..<1) < (6 + 30 * th) * dt {
            let sp = CGFloat.random(in: 25...60)
            particles.add(Particle(x: nozzle.x, y: nozzle.y, vx: -dir.x * sp + .random(in: -6...6), vy: -dir.y * sp + .random(in: -6...6),
                                   life: 0.5, color: Art.rgb(1, .random(in: 0.5...0.85), 0.3), size: 1.3, gravity: 0, decay: 2.2))
        }
        if progress > 0.965, Double.random(in: 0..<1) < 25 * dt {
            let g = geo
            let side = P(-g.out3.y, g.out3.x)
            let k = CGFloat.random(in: -1...1)
            particles.add(Particle(x: g.p3.x + side.x * k * 6, y: g.p3.y + side.y * k * 6, vx: side.x * k * 30 + g.out3.x * 8,
                                   vy: side.y * k * 30 + g.out3.y * 8, life: 1.4, color: dest.base.withAlphaComponent(0.5),
                                   size: 2, gravity: 0, decay: 0.8, soft: true, grow: 5))
        }
    }

    func spawnDust(dt: Double) {
        let a = astronautRest
        if a.crouch > 0.8, Double.random(in: 0..<1) < 6 * dt {
            let x = a.x - 7
            particles.add(Particle(x: x, y: surfaceY(x) - 1, vx: .random(in: -6...6), vy: .random(in: -10 ... -3), life: 1.6,
                                   color: lastDest.ground.withAlphaComponent(0.5), size: 1.6, gravity: 4, decay: 0.7, soft: true, grow: 3))
        }
    }

    // MARK: Done / rest: on the surface

    var rocketParkX: CGFloat { bounds.width - 95 }
    private var rockX: CGFloat { bounds.width * 0.42 }

    func surfaceY(_ x: CGFloat) -> CGFloat {
        let k = x / bounds.width
        return bounds.height - 27 - 30 * k * (1 - k)
    }

    /// Where the astronaut is during the break, and what they're doing.
    var astronautRest: (x: CGFloat, facing: CGFloat, walking: Bool, crouch: CGFloat, carry: Bool) {
        let p = progress
        let home = rocketParkX - 20, work = rockX + 12
        if p < 0.1 { return (home + (work - home) * smooth01(p / 0.1), -1, p > 0.002, 0, false) }
        if p < 0.85 {
            let crouch = CGFloat(Art.keys(t / 3.4, [(0, [0]), (0.35, [0]), (0.45, [1]), (0.75, [1]), (0.85, [0])])[0])
            return (work + CGFloat(sin(t * 0.35)) * 5, -1, false, crouch, false)
        }
        return (work + (home - work) * smooth01((p - 0.85) / 0.15), 1, p < 0.998, 0, true)
    }

    func drawSurface(_ d: Destination, rest: Bool) {
        let w = bounds.width, h = bounds.height
        let sky = NSRect(x: 0, y: dropTop - 1, width: w, height: h - dropTop + 1)
        let airless = d.site == "the Moon" || d.site == "Europa"
        if airless { drawSpace(in: sky, drift: 0) } else { Art.vFill(NSBezierPath(rect: sky), d.skyTop, d.skyBottom) }

        // what hangs in the sky
        switch d.site {
        case "the Moon": drawEarth(center: P(78, dropTop + 40), radius: 11, small: true)
        case "Mars":
            Art.glow(P(92, dropTop + 30), radius: 6, color: Art.rgb(0.6, 0.8, 1, 0.6))
            Art.oval(P(92, dropTop + 30), 1.2).fill(with: Art.rgb(0.8, 0.9, 1))
        case "Europa": drawPlanet(Self.destinations[3], center: P(95, dropTop + 64), radius: 48, small: false)
        case "Titan": withAlpha(0.35) { drawPlanet(Self.destinations[4], center: P(100, dropTop + 46), radius: 24, small: false) }
        default: break
        }
        if !airless {
            for i in 0..<5 {
                let x = (hash01(i + 90) * w + CGFloat(t) * 4 * (0.5 + hash01(i + 91))).truncatingRemainder(dividingBy: w + 120) - 60
                Art.glow(P(x, dropTop + 18 + hash01(i + 92) * 40), radius: 60, color: d.skyBottom.withAlphaComponent(0.18), squash: 0.18)
            }
        }

        // ground
        let ground = NSBezierPath()
        ground.move(to: P(0, h))
        var x: CGFloat = 0
        while x <= w { ground.line(to: P(x, surfaceY(x))); x += 6 }
        ground.line(to: P(w, surfaceY(w))); ground.line(to: P(w, h)); ground.close()
        Art.vFill(ground, d.ground, d.groundDark)
        if !airless {
            Art.glow(P(w / 2, surfaceY(w / 2) - 2), radius: w * 0.6, color: d.skyBottom.withAlphaComponent(0.35), squash: 0.06)
        }
        Art.clipped(ground) { drawGroundDetail(d) }
        Art.line(Art.shade(d.ground, 0.25).withAlphaComponent(0.7), 0.8, P(0, surfaceY(0)), P(w * 0.25, surfaceY(w * 0.25)),
                 P(w / 2, surfaceY(w / 2)), P(w * 0.75, surfaceY(w * 0.75)), P(w, surfaceY(w)))

        // sample outcrop
        for i in 0..<5 {
            let rx = rockX - 18 + CGFloat(i) * 7 + hash01(i + 120) * 3
            let ry = surfaceY(rx) + 1
            let s = 2.5 + hash01(i + 121) * 3.5
            let rock = Art.roundedPoly([P(rx - s, ry), P(rx - s * 0.7, ry - s * 0.9), P(rx + s * 0.3, ry - s * 1.1), P(rx + s, ry - s * 0.3), P(rx + s * 0.9, ry)], radius: 1)
            Art.vFill(rock, Art.shade(d.ground, 0.1), Art.shade(d.groundDark, -0.2))
        }

        // the lander, the flag, the astronaut
        let rx = rocketParkX
        Art.groundShadow(x: rx, y: surfaceY(rx), width: 34, alpha: 0.5)
        drawRocket(at: P(rx, surfaceY(rx) - 16 * 1.3), angle: -.pi / 2, scale: 1.3, throttle: 0, legs: true)
        let fx = rx - 54
        drawFlag(at: P(fx, surfaceY(fx)), wind: !airless)

        if rest {
            let a = astronautRest
            // footprints from the ladder to wherever the astronaut is
            var fpx = rx - 20
            var side: CGFloat = 1
            while fpx > a.x + 4 {
                Art.oval(P(fpx, surfaceY(fpx) + 2 + side), 1.3, 0.6).fill(with: Art.shade(d.groundDark, -0.2).withAlphaComponent(0.5))
                fpx -= 6; side = -side
            }
            drawAstronaut(at: a.x, facing: a.facing, walking: a.walking, crouch: a.crouch, wave: false, carry: a.carry)
        } else {
            drawAstronaut(at: fx + 16, facing: -1, walking: false, crouch: 0, wave: true, carry: false)
        }
    }

    private func drawGroundDetail(_ d: Destination) {
        let w = bounds.width, h = bounds.height
        switch d.site {
        case "the Moon", "Europa":
            for i in 0..<(d.site == "Europa" ? 4 : 11) {
                let cx = hash01(i * 4 + 200) * w
                let cy = surfaceY(cx) + 5 + hash01(i * 4 + 201) * (h - surfaceY(cx) - 6)
                let s = 3 + hash01(i * 4 + 202) * 9
                Art.oval(P(cx, cy), s, s * 0.3).fill(with: Art.shade(d.groundDark, -0.15).withAlphaComponent(0.45))
                let rim = NSBezierPath()
                rim.appendArc(withCenter: P(cx, cy), radius: s, startAngle: 10, endAngle: 170)
                var tr = AffineTransform(translationByX: cx, byY: cy); tr.scale(x: 1, y: 0.3); tr.translate(x: -cx, y: -cy)
                rim.transform(using: tr)
                rim.lineWidth = 0.7; Art.shade(d.ground, 0.3).withAlphaComponent(0.5).setStroke(); rim.stroke()
            }
            if d.site == "Europa" {
                for i in 0..<6 {
                    let y0 = surfaceY(0) + 3 + hash01(i + 220) * 20
                    let crack = Art.smooth((0...5).map { k in P(CGFloat(k) * w / 5, y0 + (hash01(i * 9 + k) - 0.5) * 8) })
                    crack.lineWidth = 0.8; Art.rgb(0.6, 0.35, 0.22, 0.5).setStroke(); crack.stroke()
                }
            }
        case "Titan":
            for i in 0..<7 {
                let y0 = surfaceY(0) + 4 + CGFloat(i) * 3.5
                let dune = Art.smooth((0...10).map { k in P(CGFloat(k) * w / 10, y0 + sin(CGFloat(k) * 1.4 + CGFloat(i)) * 2) })
                dune.lineWidth = 1; Art.shade(d.groundDark, -0.2).withAlphaComponent(0.35).setStroke(); dune.stroke()
            }
        case "Venus":
            for i in 0..<10 {
                let cx = hash01(i * 3 + 240) * w, cy = surfaceY(cx) + 4 + hash01(i * 3 + 241) * 18
                Art.line(Art.shade(d.groundDark, -0.2).withAlphaComponent(0.4), 0.7, P(cx - 14, cy), P(cx + 10, cy + 2), P(cx + 18, cy - 1))
            }
        default: break
        }
        for i in 0..<16 {
            let cx = hash01(i * 3 + 300) * w
            let cy = surfaceY(cx) + 3 + hash01(i * 3 + 301) * (h - surfaceY(cx) - 4)
            let s = 0.8 + hash01(i * 3 + 302) * 2
            Art.oval(P(cx, cy), s * 1.3, s).fill(with: Art.shade(d.groundDark, -0.25).withAlphaComponent(0.7))
            Art.oval(P(cx - s * 0.3, cy - s * 0.4), s * 0.6, s * 0.35).fill(with: Art.shade(d.ground, 0.3).withAlphaComponent(0.5))
        }
    }

    private func drawFlag(at base: NSPoint, wind: Bool) {
        let top = P(base.x, base.y - 28)
        Art.line(RC.steel, 1, base, top)
        let fw: CGFloat = 15, fh: CGFloat = 10
        let flag = NSBezierPath()
        let wave = wind ? CGFloat(sin(t * 3)) * 1.2 : 0
        flag.move(to: top)
        flag.curve(to: P(top.x + fw, top.y + wave), controlPoint1: P(top.x + fw * 0.35, top.y - wave), controlPoint2: P(top.x + fw * 0.7, top.y + wave))
        flag.line(to: P(top.x + fw, top.y + fh + wave))
        flag.curve(to: P(top.x, top.y + fh), controlPoint1: P(top.x + fw * 0.7, top.y + fh + wave), controlPoint2: P(top.x + fw * 0.35, top.y + fh - wave))
        flag.close()
        Art.vFill(flag, Art.rgb(1, 0.6, 0.2), Art.rgb(0.85, 0.35, 0.1))
        Art.oval(P(top.x + fw / 2, top.y + fh / 2 + wave * 0.3), 3).fill(with: .white)
        Art.roundedPoly([P(top.x + fw / 2 - 1.3, top.y + fh / 2 + 1.5), P(top.x + fw / 2, top.y + fh / 2 - 2),
                         P(top.x + fw / 2 + 1.3, top.y + fh / 2 + 1.5)], radius: 0.3).fill(with: RC.red)
        if !wind { Art.line(RC.steel, 0.8, top, P(top.x + fw, top.y)) }   // no air: a rod keeps it open
    }

    private func drawAstronaut(at x: CGFloat, facing: CGFloat, walking: Bool, crouch: CGFloat, wave: Bool, carry: Bool) {
        let ph = CGFloat(t * 3.6)
        let hop = walking ? abs(sin(ph)) * 4 : 0
        let foot = P(x, surfaceY(x) + 1)
        Art.groundShadow(x: x, y: foot.y, width: 12 - hop, alpha: 0.4)
        Art.at(P(foot.x, foot.y - hop), mirror: facing < 0) {
            let legPh = walking ? sin(ph) : 0
            let hip = P(0, -9 + crouch * 3)
            Art.limb(hip, P(-1.5 - 2.5 * legPh, 0), l1: 5, l2: 5, bend: -1, width: 3, color: RC.suitShade)
            Art.limb(hip, P(1.5 + 2.5 * legPh, 0), l1: 5, l2: 5, bend: -1, width: 3, color: RC.suit)
            for fx in [-1.5 - 2.5 * legPh, 1.5 + 2.5 * legPh] { Art.rr(NSRect(x: fx - 1.6, y: -1.4, width: 3.6, height: 1.8), 0.8).fill(with: RC.steelDark) }
            Art.at(hip, rotate: crouch * 0.5) {
                Art.vFill(Art.rr(NSRect(x: -6.8, y: -9.5, width: 3.4, height: 8), 1.2), RC.steel, RC.steelDark)
                let torso = Art.rr(NSRect(x: -4, y: -10, width: 8, height: 10.5), 3)
                Art.hFill(torso, RC.suit, RC.suitShade)
                Art.rr(NSRect(x: -1.6, y: -7, width: 3.6, height: 2.6), 0.6).fill(with: Art.rgb(0.3, 0.5, 0.85))
                Art.oval(P(-1, -7.8), 0.5).fill(with: Art.rgb(1, 0.3, 0.3))
                let head = P(0.3, -13.5)
                Art.vFill(Art.oval(head, 4.6), RC.suit, RC.suitShade)
                let visor = Art.oval(P(head.x + 1.6, head.y + 0.1), 2.9, 2.7)
                Art.vFill(visor, Art.rgb(1, 0.85, 0.45), Art.rgb(0.6, 0.35, 0.1))
                Art.oval(P(head.x + 0.9, head.y - 1), 0.9, 0.6).fill(with: NSColor.white.withAlphaComponent(0.75))
                let sh = P(0.5, -8.5)
                let hand: NSPoint
                if wave {
                    let a = -2.0 + 0.5 * sin(t * 6)
                    hand = P(sh.x + 4 + 6 * CGFloat(cos(a)), sh.y - 2 + 6 * CGFloat(sin(a)))
                } else if crouch > 0 {
                    hand = P(sh.x + 4 + 3 * crouch, sh.y + 6 + 3 * crouch)
                } else if carry {
                    hand = P(sh.x + 5, sh.y + 4)
                } else {
                    hand = P(sh.x + 2 * (walking ? -sin(ph) : 0) + 1, sh.y + 7)
                }
                Art.limb(sh, hand, l1: 4.5, l2: 4.5, bend: 1, width: 2.4, color: RC.suit)
                Art.oval(hand, 1.3).fill(with: RC.steel)
                if carry {
                    Art.vFill(Art.rr(NSRect(x: hand.x - 1, y: hand.y - 1, width: 5, height: 3.6), 0.8), RC.steel, RC.steelDark)
                }
            }
        }
    }
}
