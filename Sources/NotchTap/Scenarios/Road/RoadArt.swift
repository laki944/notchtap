import AppKit

enum RoadColors {
    static let asphalt = Art.rgb(0.21, 0.215, 0.23)
    static let gravel = Art.rgb(0.56, 0.53, 0.48)
    static let dirt = Art.rgb(0.46, 0.32, 0.20)
    static let dirtDark = Art.rgb(0.30, 0.20, 0.12)
    static let grass = Art.rgb(0.13, 0.27, 0.13)
    static let yellow = Art.rgb(0.98, 0.74, 0.12)
    static let yellowDark = Art.rgb(0.80, 0.55, 0.07)
    static let orange = Art.rgb(0.98, 0.45, 0.10)
    static let steel = Art.rgb(0.62, 0.64, 0.67)
    static let tire = Art.rgb(0.10, 0.10, 0.11)
    static let glass = Art.rgb(0.45, 0.66, 0.82)
    static let skin = Art.rgb(0.91, 0.71, 0.55)
    static let truckBlue = Art.rgb(0.18, 0.42, 0.80)
    static let wood = Art.rgb(0.60, 0.42, 0.23)
    static let jeans = Art.rgb(0.18, 0.25, 0.43)
    static let brick = Art.rgb(0.62, 0.18, 0.13)
    static let lamp = Art.rgb(1.0, 0.87, 0.58)
}

private typealias C = RoadColors
private func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
private func wrap(_ v: CGFloat, _ m: CGFloat) -> CGFloat { let r = v.truncatingRemainder(dividingBy: m); return r < 0 ? r + m : r }
private func dir(_ a: Double) -> NSPoint { P(CGFloat(cos(a)), CGFloat(sin(a))) }
private func add(_ a: NSPoint, _ d: NSPoint, _ k: CGFloat) -> NSPoint { P(a.x + d.x * k, a.y + d.y * k) }
private func lerpP(_ a: NSPoint, _ b: NSPoint, _ k: CGFloat) -> NSPoint { P(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k) }

// MARK: - Construction site

extension RoadScenario {
    /// During the break the camera pans right, toward the burger place.
    var restPan: CGFloat { phase == .rest ? 130 * smooth01(progress / 0.02) : 0 }
    var sceneScroll: CGFloat { CGFloat(liveBuilt) * Self.pxPerMeter - bounds.width * 0.42 + restPan }
    var frontX: CGFloat { CGFloat(liveBuilt) * Self.pxPerMeter - sceneScroll }
    /// Wheels and feet stand on this line (middle of the road band, for depth).
    var laneY: CGFloat { groundY + 10 }

    // Positions of the crew relative to the front of the road.
    var excavatorX: CGFloat { frontX + 122 }
    var workerX: CGFloat { frontX + 40 }
    var lightX: CGFloat { frontX + 82 }

    static let digPeriod = 5.5, shovelPeriod = 1.7, truckPeriod = 12.0

    /// True once per period when the cycle passes `at` (0…1) during the last frame.
    private func crossed(_ at: Double, period: Double, dt: Double) -> Bool {
        let u1 = (t / period).truncatingRemainder(dividingBy: 1)
        let u0 = ((t - dt) / period).truncatingRemainder(dividingBy: 1)
        return u0 <= u1 ? (u0 < at && u1 >= at) : (u0 < at || u1 >= at)
    }

    func spawnSiteParticles(dt: Double) {
        // Worker throws a shovel of dirt over the shoulder
        if crossed(0.64, period: Self.shovelPeriod, dt: dt) {
            let b = workerPose(t: t).blade
            let w = P(workerX + b.x, laneY + b.y)
            for _ in 0..<7 {
                particles.add(Particle(x: w.x, y: w.y, vx: .random(in: -80 ... -25), vy: .random(in: -95 ... -45),
                                       life: 0.9, color: C.dirt, size: .random(in: 1.6...2.8)))
            }
        }
        // Excavator: bite into the ground, then dump on the spoil pile
        let o = P(excavatorX, laneY)
        if crossed(0.36, period: Self.digPeriod, dt: dt) {
            let tip = excavatorJoints(excavatorPose(t: t)).tip
            for _ in 0..<6 {
                particles.add(Particle(x: o.x + tip.x, y: groundY + 6, vx: .random(in: -30...40), vy: .random(in: -70 ... -30),
                                       life: 0.7, color: C.dirtDark, size: .random(in: 1.6...2.6)))
            }
            particles.add(Particle(x: o.x + tip.x, y: groundY + 4, vx: 8, vy: -10, life: 1, color: Art.rgb(0.55, 0.45, 0.35, 0.35),
                                   size: 6, gravity: -4, decay: 0.8, soft: true, grow: 9))
        }
        let u = (t / Self.digPeriod).truncatingRemainder(dividingBy: 1)
        if u > 0.80 && u < 0.92, Double.random(in: 0..<1) < 0.55 {
            let tip = excavatorJoints(excavatorPose(t: t)).tip
            particles.add(Particle(x: o.x + tip.x + .random(in: -3...3), y: laneY + tip.y, vx: .random(in: -10...10), vy: .random(in: 0...30),
                                   life: 0.6, color: Art.shade(C.dirt, .random(in: -0.3...0.1)), size: .random(in: 1.5...2.8)))
        }
        // Diesel smoke from the excavator's stack
        if Double.random(in: 0..<1) < (u > 0.55 && u < 0.7 ? 0.25 : 0.05) {
            particles.add(Particle(x: o.x - 12, y: laneY - 44, vx: .random(in: -6...2), vy: -16, life: 1.2,
                                   color: Art.rgb(0.35, 0.35, 0.38, 0.5), size: 4, gravity: -6, decay: 0.7, soft: true, grow: 7))
        }
        // Truck tips gravel off the back of the bed
        let tr = truckState(t: t, front: frontX)
        if tr.tilt > 0.55, Double.random(in: 0..<1) < 0.8 {
            let rear = truckRearX(tr.x)
            particles.add(Particle(x: rear - .random(in: 0...4), y: laneY - 16 - 10 * tr.tilt, vx: .random(in: 0...25), vy: .random(in: 0...20),
                                   life: 0.7, color: Art.shade(C.gravel, .random(in: -0.25...0.15)), size: .random(in: 1.5...2.6)))
        }
        if abs(tr.speed) > 5, Double.random(in: 0..<1) < 0.35 {
            particles.add(Particle(x: tr.x + 30, y: laneY - 46, vx: .random(in: -4...4), vy: -14, life: 1,
                                   color: Art.rgb(0.4, 0.4, 0.42, 0.4), size: 3.5, gravity: -5, decay: 0.8, soft: true, grow: 6))
        }
        // Steam rising off the fresh asphalt behind the roller
        if Double.random(in: 0..<1) < 0.12 {
            let rx = rollerX(t: t, front: frontX)
            particles.add(Particle(x: rx + .random(in: -30...10), y: groundY + 4, vx: .random(in: -3...3), vy: -10, life: 1.3,
                                   color: NSColor(calibratedWhite: 0.85, alpha: 0.16), size: 5, gravity: -4, decay: 0.7, soft: true, grow: 8))
        }
    }

    // MARK: Scene

    func drawSite(alpha: Double, working: Bool, celebrate: Bool = false, resting: Bool = false) {
        guard let p = project else { return }
        let scroll = sceneScroll
        let fx = frontX
        let startX = -scroll
        let endX = CGFloat(p.length) * Self.pxPerMeter - scroll

        withAlpha(alpha) {
            drawBackdrop(scroll: scroll)
            drawGround(scroll: scroll, front: fx, startX: startX, gravelBase: working)

            if startX > -40 && startX < bounds.width + 40 { drawSign(x: startX - 8, label: p.from) }
            if endX > -40 && endX < bounds.width + 40 { drawFlag(x: endX + 6) }

            if !celebrate { drawSpoilPile(x: excavatorX + 92) }
            drawFloodlight(x: lightX, on: !celebrate)
            if !celebrate {
                drawCone(x: fx + 20, y: groundY + 13)
                drawCone(x: fx + 214, y: groundY + 13)
            }

            // Back to front
            let truck = working ? truckState(t: t, front: fx) : (x: fx - 98, tilt: 0, speed: 0, turn: (fx - 98) / 7.5)
            if !celebrate {
                drawTruck(front: truck.x, y: laneY - 3, tilt: truck.tilt, turn: truck.turn, reversing: truck.speed > 1)
            }
            drawExcavator(origin: P(excavatorX, laneY), t: working ? t : 0, scale: 1, working: working)
            let rx = working ? rollerX(t: t, front: fx) : fx - 150
            drawRoller(x: rx, y: laneY + 1, turn: rx / 11, scale: 1)

            if resting {
                drawStuckShovel(x: workerX + 14, y: laneY)
            } else {
                drawWorker(x: workerX, y: laneY, t: t, working: working, waving: !working)
            }

            if celebrate {
                let span = max(80, fx - max(0, startX))
                let cx = max(0, startX) + CGFloat((CACurrentMediaTime() - celebrateStart) * 70)
                    .truncatingRemainder(dividingBy: span + 60) - 30
                drawCar(x: cx, y: laneY + 2)
            }
            drawForegroundGrass(scroll: scroll)
        }
    }

    /// Night sky, distant town glow and three layers of parallax hills.
    func drawBackdrop(scroll: CGFloat) {
        let gy = groundY, top = dropTop
        let sky = NSBezierPath(rect: NSRect(x: 0, y: top, width: bounds.width, height: gy - top + 2))
        Art.vFill(sky, stops: [(Art.rgb(0, 0, 0, 0), 0), (Art.rgb(0.04, 0.06, 0.12), 0.4),
                               (Art.rgb(0.09, 0.12, 0.21), 0.82), (Art.rgb(0.17, 0.17, 0.25), 1)])
        for i in 0..<34 {
            let sx = wrap(hash01(i * 13) * 900 - scroll * 0.04, bounds.width + 20) - 10
            let sy = top + 22 + hash01(i * 7 + 3) * (gy - top - 66)
            let tw = 0.5 + 0.5 * sin(t * (1.3 + Double(hash01(i)) * 2) + Double(i))
            let a = (0.12 + 0.35 * Double(hash01(i * 5))) * (0.6 + 0.4 * tw)
            NSColor.white.withAlphaComponent(a).setFill()
            Art.oval(P(sx, sy), 0.45 + hash01(i * 3) * 0.55).fill()
        }
        Art.glow(P(bounds.width * 0.78, gy - 8), radius: 170, color: Art.rgb(0.95, 0.62, 0.32, 0.10), squash: 0.3)

        hillLayer(scroll: scroll, par: 0.12, base: 40, amp: 12, freq: 0.011, seed: 0.7,
                  top: Art.rgb(0.15, 0.18, 0.27), bottom: Art.rgb(0.11, 0.13, 0.20))
        hillLayer(scroll: scroll, par: 0.25, base: 28, amp: 9, freq: 0.019, seed: 2.1,
                  top: Art.rgb(0.10, 0.15, 0.17), bottom: Art.rgb(0.07, 0.11, 0.12), lights: true)
        hillLayer(scroll: scroll, par: 0.5, base: 13, amp: 6, freq: 0.028, seed: 4.2,
                  top: Art.rgb(0.07, 0.13, 0.10), bottom: Art.rgb(0.05, 0.09, 0.07), trees: true)
    }

    private func hillHeight(_ wx: CGFloat, base: CGFloat, amp: CGFloat, freq: CGFloat, seed: CGFloat) -> CGFloat {
        base + amp * (0.62 * sin(wx * freq + seed) + 0.38 * sin(wx * freq * 2.3 + seed * 1.7))
    }

    private func hillLayer(scroll: CGFloat, par: CGFloat, base: CGFloat, amp: CGFloat, freq: CGFloat, seed: CGFloat,
                           top: NSColor, bottom: NSColor, lights: Bool = false, trees: Bool = false) {
        let gy = groundY
        let step: CGFloat = 16
        let off = wrap(scroll * par, step)
        var pts: [NSPoint] = []
        var x = -2 * step - off
        while x <= bounds.width + 2 * step {
            pts.append(P(x, gy - hillHeight(x + scroll * par, base: base, amp: amp, freq: freq, seed: seed)))
            x += step
        }
        let path = Art.smooth(pts)
        path.line(to: P(pts.last!.x, gy + 2)); path.line(to: P(pts[0].x, gy + 2)); path.close()
        Art.vFill(path, top, bottom)

        if lights {
            for i in 0..<9 {
                let wx = CGFloat(i) * 137 + hash01(i * 31) * 60
                let sx = wrap(wx - scroll * par, bounds.width + 120) - 60
                let sy = gy - hillHeight(sx + scroll * par, base: base, amp: amp, freq: freq, seed: seed) + 4 + hash01(i) * 6
                Art.glow(P(sx, sy), radius: 4, color: Art.rgb(1, 0.78, 0.45, 0.35))
                Art.rgb(1, 0.85, 0.55, 0.9).setFill()
                NSRect(x: sx - 0.7, y: sy - 0.7, width: 1.4, height: 1.4).fill()
            }
        }
        if trees {
            let spacing: CGFloat = 11
            let first = Int(floor(scroll * par / spacing)) - 2
            for i in first...(first + Int(bounds.width / spacing) + 4) {
                guard hash01(i * 17) > 0.35 else { continue }
                let wx = CGFloat(i) * spacing + hash01(i * 5) * 6
                let sx = wx - scroll * par
                let sy = gy - hillHeight(wx, base: base, amp: amp, freq: freq, seed: seed) + 2
                let h = 7 + hash01(i * 9) * 8
                let c = Art.rgb(0.04, 0.10, 0.07)
                if hash01(i * 3) > 0.5 {
                    let tree = Art.roundedPoly([P(sx - h * 0.32, sy), P(sx, sy - h), P(sx + h * 0.32, sy)], radius: 1.2)
                    Art.vFill(tree, Art.rgb(0.07, 0.15, 0.10), c)
                } else {
                    let crown = Art.oval(P(sx, sy - h * 0.55), h * 0.38, h * 0.45)
                    Art.vFill(crown, Art.rgb(0.07, 0.15, 0.10), c)
                }
            }
        }
    }

    func drawGround(scroll: CGFloat, front fx: CGFloat, startX: CGFloat, gravelBase: Bool) {
        let gy = groundY, roadH: CGFloat = 14, w = bounds.width
        // back verge
        Art.vFill(NSBezierPath(rect: NSRect(x: 0, y: gy - 3, width: w, height: 3)), Art.rgb(0.08, 0.16, 0.09), Art.rgb(0.11, 0.21, 0.12))

        // unbuilt ground: packed dirt with ruts and stones
        let dirt = NSBezierPath(rect: NSRect(x: 0, y: gy, width: w, height: roadH))
        Art.vFill(dirt, Art.shade(C.dirt, -0.25), Art.shade(C.dirt, -0.05))
        for i in Int(floor(scroll / 7))...Int(ceil((scroll + w) / 7)) {
            let sx = CGFloat(i) * 7 - scroll + hash01(i) * 5
            guard sx > fx + 4 else { continue }
            let sy = gy + 2 + hash01(i * 3) * (roadH - 4)
            let sz = 0.8 + hash01(i * 7) * 1.6
            Art.shade(C.dirt, hash01(i * 11) > 0.5 ? -0.4 : 0.18).setFill()
            Art.oval(P(sx, sy), sz * 1.3, sz * 0.8).fill()
        }
        Art.line(Art.shade(C.dirt, -0.35).withAlphaComponent(0.6), 1.2, P(fx, gy + 5), P(w, gy + 5))
        Art.line(Art.shade(C.dirt, -0.35).withAlphaComponent(0.6), 1.2, P(fx, gy + 10), P(w, gy + 10))

        // compacted gravel base just ahead of the asphalt
        if gravelBase {
            let g = NSBezierPath(rect: NSRect(x: fx - 2, y: gy, width: 34, height: roadH))
            Art.vFill(g, Art.shade(C.gravel, -0.15), Art.shade(C.gravel, -0.35))
            for i in 0..<40 {
                let sx = fx + hash01(i * 19 + Int(scroll / 4)) * 32
                let sy = gy + 1 + hash01(i * 23) * (roadH - 2)
                Art.shade(C.gravel, Double(hash01(i * 29)) * 0.5 - 0.2).setFill()
                Art.oval(P(sx, sy), 0.9 + hash01(i) * 0.6).fill()
            }
        }

        // finished asphalt with curb, texture and markings
        let aStart = max(0, startX)
        guard fx > aStart else { return }
        let asphalt = NSBezierPath(rect: NSRect(x: aStart, y: gy, width: fx - aStart, height: roadH))
        Art.vFill(asphalt, Art.shade(C.asphalt, 0.12), Art.shade(C.asphalt, -0.25))
        Art.clipped(asphalt) {
            for i in Int(floor((scroll + aStart) / 5))...Int(ceil((scroll + fx) / 5)) {
                let sx = CGFloat(i) * 5 - scroll + hash01(i) * 4
                NSColor.white.withAlphaComponent(0.05 + 0.05 * hash01(i * 3)).setFill()
                NSRect(x: sx, y: gy + 1 + hash01(i * 7) * (roadH - 2), width: 1, height: 0.8).fill()
            }
            // fresh, still-dark asphalt near the front with a soft sheen
            let fresh = NSBezierPath(rect: NSRect(x: fx - 70, y: gy, width: 70, height: roadH))
            Art.hFill(fresh, NSColor.black.withAlphaComponent(0), NSColor.black.withAlphaComponent(0.25))
        }
        Art.vFill(NSBezierPath(rect: NSRect(x: aStart, y: gy, width: fx - aStart, height: 1.2)),
                  NSColor.white.withAlphaComponent(0.55), NSColor.white.withAlphaComponent(0.25))
        Art.vFill(NSBezierPath(rect: NSRect(x: aStart, y: gy + roadH, width: fx - aStart, height: 2.5)),
                  Art.rgb(0.62, 0.62, 0.60), Art.rgb(0.35, 0.35, 0.34))
        let dash: CGFloat = 30
        var wx = floor((scroll + aStart) / dash) * dash
        while wx - scroll < fx - 34 {
            let sx = wx - scroll
            if sx >= aStart - 14 {
                let r = NSRect(x: max(aStart, sx), y: gy + roadH / 2 - 0.8, width: min(14, sx + 14 - aStart), height: 1.6)
                if r.width > 0 { Art.rr(r, 0.8).fill(with: Art.rgb(1, 0.86, 0.35, 0.9)) }
            }
            wx += dash
        }
    }

    func drawForegroundGrass(scroll: CGFloat) {
        let y0 = groundY + 16.5, w = bounds.width
        Art.vFill(NSBezierPath(rect: NSRect(x: 0, y: y0, width: w, height: bounds.height - y0)),
                  Art.rgb(0.12, 0.25, 0.12), Art.rgb(0.05, 0.11, 0.06))
        let spacing: CGFloat = 4
        let first = Int(floor(scroll / spacing))
        for i in first...(first + Int(w / spacing) + 1) {
            let sx = CGFloat(i) * spacing - scroll + hash01(i) * 3
            let h = 2 + hash01(i * 7) * 4
            let lean = (hash01(i * 3) - 0.5) * 3 + CGFloat(sin(t * 1.4 + Double(i) * 0.3)) * 0.5
            Art.line(Art.rgb(0.16, 0.33, 0.15, 0.9), 1, P(sx, y0 + 1), P(sx + lean, y0 - h))
        }
    }

    // MARK: Props

    func drawFloodlight(x: CGFloat, on: Bool) {
        let base = groundY + 1, top = groundY - 54
        let head = P(x, top)
        if on {
            Art.beam(from: P(x - 3, top + 2), to: P(x - 52, groundY + 8), startWidth: 4, endWidth: 110,
                     color: C.lamp.withAlphaComponent(0.11))
            Art.glow(P(x - 40, groundY + 7), radius: 95, color: C.lamp.withAlphaComponent(0.16), squash: 0.16, core: 0.2)
        }
        Art.line(Art.rgb(0.25, 0.26, 0.28), 1.2, P(x - 7, base), P(x, base - 12), P(x + 7, base))
        Art.taper(P(x, base - 2), P(x, top + 3), 2.6, 1.6).fill(with: Art.rgb(0.42, 0.44, 0.47))
        Art.line(Art.rgb(0.3, 0.31, 0.33), 1.6, P(x - 8, top), P(x + 8, top))
        for dx in [-5, 5] as [CGFloat] {
            let lamp = Art.rr(NSRect(x: head.x + dx - 3.5, y: top - 3, width: 7, height: 5), 1.5)
            Art.lit(lamp, Art.rgb(0.3, 0.31, 0.34))
            if on {
                Art.glow(P(head.x + dx, top + 1), radius: 9, color: C.lamp.withAlphaComponent(0.55), core: 0.15)
                Art.rr(NSRect(x: head.x + dx - 2.5, y: top, width: 5, height: 1.8), 0.9).fill(with: Art.rgb(1, 0.96, 0.82))
            }
        }
    }

    func drawSpoilPile(x: CGFloat) {
        let y = groundY + 9
        Art.groundShadow(x: x, y: y + 1, width: 50, alpha: 0.4)
        let pile = Art.smooth([P(x - 24, y), P(x - 13, y - 7), P(x - 3, y - 13), P(x + 7, y - 11), P(x + 17, y - 5), P(x + 25, y)])
        pile.close()
        Art.vFill(pile, Art.shade(C.dirt, 0.08), Art.shade(C.dirt, -0.35))
        for i in 0..<14 {
            let px = x - 18 + hash01(i * 7) * 36
            let py = y - 2 - hash01(i * 3) * 8 * (1 - abs(px - x) / 26)
            Art.shade(C.dirt, hash01(i) > 0.5 ? -0.35 : 0.2).setFill()
            Art.oval(P(px, py), 1 + hash01(i * 5) * 0.8, 0.8).fill()
        }
    }

    func drawCone(x: CGFloat, y: CGFloat, scale s: CGFloat = 1) {
        Art.groundShadow(x: x + 1, y: y, width: 12 * s, alpha: 0.5)
        Art.at(P(x, y), scale: s) {
            let cone = Art.roundedPoly([P(-3.8, 0), P(-1.1, -11.5), P(1.1, -11.5), P(3.8, 0)], radius: 0.9)
            Art.hFill(cone, Art.shade(C.orange, 0.2), Art.shade(C.orange, -0.3))
            Art.clipped(cone) {
                Art.hFill(NSBezierPath(rect: NSRect(x: -5, y: -7.6, width: 10, height: 2)),
                          Art.rgb(1, 1, 1, 0.95), Art.rgb(0.75, 0.75, 0.78, 0.95))
            }
            Art.rr(NSRect(x: -5.2, y: -1.4, width: 10.4, height: 2), 0.9).fill(with: Art.shade(C.orange, -0.35))
        }
    }

    func drawSign(x: CGFloat, label: String) {
        let post = groundY + 2
        Art.line(Art.rgb(0.5, 0.52, 0.55), 1.4, P(x, post), P(x, post - 24))
        let s = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 8, weight: .bold),
                                                                .foregroundColor: NSColor.white])
        let w = s.size().width + 10
        let r = NSRect(x: x - w / 2, y: post - 36, width: w, height: 12)
        Art.glow(P(x, r.midY), radius: w * 0.7, color: Art.rgb(0.3, 0.5, 1, 0.12), squash: 0.4)
        let board = Art.rr(r, 3)
        Art.vFill(board, Art.rgb(0.22, 0.52, 0.98), Art.rgb(0.10, 0.30, 0.72))
        NSColor.white.withAlphaComponent(0.6).setStroke(); let b = Art.rr(r.insetBy(dx: 1, dy: 1), 2.2); b.lineWidth = 0.6; b.stroke()
        s.draw(at: P(r.minX + 5, r.minY + 0.5))
    }

    func drawFlag(x: CGFloat) {
        let post = groundY + 2, top = post - 32
        Art.line(Art.rgb(0.9, 0.9, 0.92), 1.3, P(x, post), P(x, top))
        Art.oval(P(x, top), 1.3).fill(with: Art.rgb(1, 0.85, 0.3))
        let cols = 5, rows = 3
        let cw: CGFloat = 3.2, ch: CGFloat = 3
        func pt(_ c: Int, _ r: Int) -> NSPoint {
            let k = CGFloat(c) / CGFloat(cols)
            let wave = CGFloat(sin(t * 5 - Double(c) * 0.9)) * 1.4 * k
            return P(x + CGFloat(c) * cw, top + 1 + CGFloat(r) * ch + wave)
        }
        for r in 0..<rows { for c in 0..<cols {
            let q = NSBezierPath()
            q.move(to: pt(c, r)); q.line(to: pt(c + 1, r)); q.line(to: pt(c + 1, r + 1)); q.line(to: pt(c, r + 1)); q.close()
            ((r + c) % 2 == 0 ? Art.rgb(0.96, 0.96, 0.96) : Art.rgb(0.08, 0.08, 0.1)).setFill()
            q.fill()
        } }
    }

    func drawStuckShovel(x: CGFloat, y: CGFloat) {
        Art.line(C.wood, 1.5, P(x, y - 1), P(x + 6, y - 19))
        Art.line(Art.shade(C.wood, -0.3), 2.6, P(x + 5.5, y - 18), P(x + 7.5, y - 20.5))
        Art.roundedPoly([P(x - 2.5, y - 3), P(x + 2.5, y - 2), P(x + 1.5, y + 3), P(x - 2, y + 2.5)], radius: 1)
            .fill(with: Art.rgb(0.55, 0.57, 0.6))
    }

    // MARK: Excavator

    /// Dig cycle as keyframes: (boom, stick, bucket angle, load). Angles are absolute, y down.
    func excavatorPose(t: Double) -> [Double] {
        Art.keys(t / Self.digPeriod, [
            (0.00, [-0.78, 0.25, 0.95, 0]),
            (0.18, [-0.42, 0.95, 2.25, 0]),
            (0.34, [-0.20, 1.30, 2.10, 0]),
            (0.48, [-0.24, 1.12, 0.45, 1]),
            (0.64, [-0.92, 0.30, 0.15, 1]),
            (0.80, [-0.58, 0.05, 2.35, 0.4]),
            (0.90, [-0.60, 0.10, 2.40, 0]),
        ])
    }

    func excavatorJoints(_ p: [Double]) -> (p0: NSPoint, p1: NSPoint, p2: NSPoint, tip: NSPoint) {
        let p0 = P(16, -28)
        let p1 = add(p0, dir(p[0]), 44)
        let p2 = add(p1, dir(p[1]), 32)
        return (p0, p1, p2, add(p2, dir(p[2]), 13))
    }

    func drawExcavator(origin o: NSPoint, t: Double, scale s: CGFloat, working: Bool) {
        let pose = working ? excavatorPose(t: t) : [-1.02, 1.32, 2.0, 0]   // idle: arm folded in
        let j = excavatorJoints(pose)
        let hum = working ? CGFloat(sin(t * 33)) * 0.18 : 0
        Art.groundShadow(x: o.x + 4 * s, y: o.y, width: 90 * s)
        Art.at(o, scale: s) {
            // undercarriage
            let track = Art.rr(NSRect(x: -37, y: -14, width: 74, height: 14), 7)
            Art.vFill(track, Art.rgb(0.24, 0.24, 0.25), Art.rgb(0.06, 0.06, 0.07))
            let links = Art.rr(NSRect(x: -36, y: -13, width: 72, height: 12), 6)
            links.lineWidth = 1.8
            links.setLineDash([1.8, 1.9], count: 2, phase: 0)
            Art.rgb(0.34, 0.34, 0.36).setStroke(); links.stroke()
            for (cx, r) in [(-29, 4.6), (-17, 3.4), (-6, 3.4), (5, 3.4), (16, 3.4), (29, 4.6)] as [(CGFloat, CGFloat)] {
                let wheel = Art.oval(P(cx, -7), r)
                Art.vFill(wheel, Art.rgb(0.5, 0.5, 0.52), Art.rgb(0.18, 0.18, 0.2))
                Art.oval(P(cx, -7), r * 0.35).fill(with: Art.rgb(0.62, 0.62, 0.64))
            }
            Art.rr(NSRect(x: -20, y: -19, width: 38, height: 5.5), 2).fill(with: Art.rgb(0.2, 0.2, 0.22))

            Art.at(P(0, hum)) {
                // house: counterweight, engine deck, cab
                let cw = Art.roundedPoly([P(-40, -18), P(-40, -31), P(-33, -36), P(-18, -36), P(-18, -18)], radius: 3.5)
                Art.lit(cw, C.yellowDark, light: 0.15, dark: 0.35)
                let body = Art.roundedPoly([P(-25, -18), P(-25, -36), P(2, -37), P(25, -34), P(27, -18)], radius: 3)
                Art.lit(body, C.yellow, light: 0.3, dark: 0.28)
                Art.gloss(body, strength: 0.18)
                for gy in [-31, -28, -25] as [CGFloat] {
                    Art.line(Art.shade(C.yellowDark, -0.45).withAlphaComponent(0.7), 0.9, P(-18, gy), P(-6, gy))
                }
                Art.line(Art.rgb(0.1, 0.1, 0.1, 0.35), 0.8, P(-24, -21), P(26, -21))
                Art.taper(P(-12, -36), P(-12, -45), 2.6, 2.2).fill(with: Art.rgb(0.28, 0.28, 0.3))
                Art.rr(NSRect(x: -14, y: -46.5, width: 4, height: 1.6), 0.6).fill(with: Art.rgb(0.2, 0.2, 0.22))

                let cab = Art.roundedPoly([P(0, -35), P(0, -59), P(12, -61), P(20, -53), P(23, -35)], radius: 3)
                Art.lit(cab, C.yellow, light: 0.25, dark: 0.3)
                let glass = Art.roundedPoly([P(3, -38), P(3, -56), P(11, -58), P(18, -51), P(20, -38)], radius: 2)
                Art.vFill(glass, Art.rgb(0.50, 0.70, 0.86), Art.rgb(0.10, 0.17, 0.27))
                Art.clipped(glass) {
                    Art.rr(NSRect(x: 5.5, y: -45, width: 9, height: 8), 3).fill(with: Art.shade(C.orange, -0.2))
                    Art.oval(P(10, -48), 2.6).fill(with: C.skin)
                    let hat = NSBezierPath(); hat.appendArc(withCenter: P(10, -48.6), radius: 3, startAngle: 180, endAngle: 0, clockwise: false)
                    hat.close(); hat.fill(with: C.yellow)
                    let shine = NSBezierPath()
                    shine.move(to: P(9, -60)); shine.line(to: P(14, -60)); shine.line(to: P(6, -36)); shine.line(to: P(1, -36)); shine.close()
                    shine.fill(with: NSColor.white.withAlphaComponent(0.16))
                }
                let frame = glass.copy() as! NSBezierPath
                frame.lineWidth = 1; Art.shade(C.yellowDark, -0.2).setStroke(); frame.stroke()
                if working {
                    Art.glow(P(21, -58), radius: 7, color: C.lamp.withAlphaComponent(0.7), core: 0.2)
                    Art.beam(from: P(21, -58), to: P(66, -4), startWidth: 3, endWidth: 40, color: C.lamp.withAlphaComponent(0.08))
                }
                Art.rr(NSRect(x: 18, y: -60, width: 5, height: 3), 1).fill(with: Art.rgb(0.25, 0.25, 0.27))

                // arm: boom cylinder, boom, stick cylinder, stick, bucket
                let d1 = dir(pose[0]), d2 = dir(pose[1])
                let n1 = P(d1.y, -d1.x)          // perpendicular, pointing "up" from the boom
                let boomMid = add(add(j.p0, d1, 18), n1, -3.5)
                cylinder(P(10, -22), boomMid, width: 3.6)
                let boom = Art.taper(j.p0, j.p1, 10, 6.5, bulge: -5)
                Art.lit(boom, C.yellow, light: 0.25, dark: 0.3)
                Art.gloss(boom, strength: 0.15)
                let stickRoot = add(j.p1, d2, -7)
                cylinder(add(add(j.p0, d1, 26), n1, 5), add(stickRoot, P(-d2.y, d2.x), -2), width: 3)
                let stick = Art.taper(stickRoot, j.p2, 6.5, 4.6)
                Art.lit(stick, C.yellowDark, light: 0.25, dark: 0.3)
                for pin in [j.p0, j.p1, j.p2] {
                    Art.oval(pin, 2.1).fill(with: Art.rgb(0.35, 0.36, 0.38))
                    Art.oval(pin, 0.9).fill(with: Art.rgb(0.75, 0.76, 0.78))
                }
                Art.at(j.p2, rotate: CGFloat(pose[2])) {
                    let bucket = Art.roundedPoly([P(-2, -4), P(8, -6.5), P(13, -1.5), P(11, 4.5), P(0, 4)], radius: 1.6)
                    Art.vFill(bucket, Art.rgb(0.42, 0.42, 0.44), Art.rgb(0.16, 0.16, 0.18))
                    for k in 0..<3 {
                        let ty = -2.6 + CGFloat(k) * 2.6
                        Art.roundedPoly([P(12, ty - 1), P(15.5, ty), P(12, ty + 1)], radius: 0.3).fill(with: Art.rgb(0.7, 0.71, 0.73))
                    }
                    if pose[3] > 0.05 {
                        let k = CGFloat(pose[3])
                        let load = Art.oval(P(6, -5), 5.5 * k, 3 * k)
                        Art.vFill(load, Art.shade(C.dirt, 0.1), Art.shade(C.dirt, -0.3))
                    }
                }
            }
        }
    }

    private func cylinder(_ a: NSPoint, _ b: NSPoint, width w: CGFloat) {
        let m = lerpP(a, b, 0.55)
        Art.line(Art.rgb(0.22, 0.23, 0.25), w, a, m)
        Art.line(Art.rgb(0.86, 0.88, 0.91), w * 0.5, m, b)
    }

    // MARK: Dump truck

    /// The truck backs up to the front of the road, tips its gravel, then drives off.
    /// `x` is the front bumper (the truck faces left), `speed` > 0 while reversing.
    func truckState(t: Double, front: CGFloat) -> (x: CGFloat, tilt: CGFloat, speed: CGFloat, turn: CGFloat) {
        let far = front - 420, near = front - 98
        let u = (t / Self.truckPeriod).truncatingRemainder(dividingBy: 1)
        let k = Art.keys(u, [(0.0, [Double(far), 0]), (0.30, [Double(near), 0]), (0.36, [Double(near), 1]),
                             (0.52, [Double(near), 1]), (0.60, [Double(near), 0]), (0.66, [Double(near), 0])])
        let x = CGFloat(k[0])
        let du = 0.002
        let x2 = CGFloat(Art.keys(u + du, [(0.0, [Double(far), 0]), (0.30, [Double(near), 0]), (0.36, [Double(near), 1]),
                                         (0.52, [Double(near), 1]), (0.60, [Double(near), 0]), (0.66, [Double(near), 0])])[0])
        return (x, CGFloat(k[1]), (x2 - x) / CGFloat(du * Self.truckPeriod), x / 7.5)
    }
    func truckRearX(_ front: CGFloat) -> CGFloat { front + 86 }

    func drawTruck(front x: CGFloat, y: CGFloat, tilt: CGFloat, turn: CGFloat, reversing: Bool, scale s: CGFloat = 0.95) {
        Art.groundShadow(x: x + 44 * s, y: y, width: 96 * s)
        let bounce = CGFloat(sin(Double(turn) * 2.1)) * (reversing ? 0.35 : 0)
        Art.at(P(x, y), scale: s, mirror: true) {
            // front faces local +x (world left after mirroring)
            if !reversing {
                Art.beam(from: P(0, -19), to: P(80, -2), startWidth: 3, endWidth: 30, color: C.lamp.withAlphaComponent(0.14))
            }
            Art.at(P(0, bounce)) {
                Art.rr(NSRect(x: -84, y: -15, width: 82, height: 5), 2).fill(with: Art.rgb(0.16, 0.16, 0.18))
                Art.lit(Art.rr(NSRect(x: -42, y: -15, width: 12, height: 6), 2.5), Art.rgb(0.55, 0.56, 0.6))

                // hydraulic ram and bed
                let pivot = P(-84, -15)
                let ang = -0.72 * tilt
                if tilt > 0.02 {
                    let bp = P(36, -1)
                    let world = P(pivot.x + bp.x * cos(ang) - bp.y * sin(ang), pivot.y + bp.x * sin(ang) + bp.y * cos(ang))
                    cylinder(P(-46, -15), world, width: 3.2)
                }
                Art.at(pivot, rotate: ang) {
                    let bed = Art.roundedPoly([P(0, 0), P(-1, -19), P(55, -20), P(57, 0)], radius: 2.5)
                    let loadK = 1 - max(0, min(1, (tilt - 0.35) / 0.6))
                    if loadK > 0.02 {
                        let peak = -19 - 8 * loadK
                        let shift = 10 * (1 - loadK)
                        let load = Art.smooth([P(1, -18), P(10 - shift, peak + 2), P(24 - shift, peak), P(40 - shift, peak + 1.5), P(54, -18)])
                        load.close()
                        Art.vFill(load, Art.shade(C.gravel, 0.15), Art.shade(C.gravel, -0.3))
                        for i in 0..<16 {
                            let gx = 4 + hash01(i * 7) * 48
                            Art.shade(C.gravel, hash01(i) > 0.5 ? -0.35 : 0.25).setFill()
                            Art.oval(P(gx, -19 - hash01(i * 3) * 5 * loadK), 0.9).fill()
                        }
                    }
                    Art.lit(bed, C.orange, light: 0.22, dark: 0.35)
                    Art.gloss(bed, strength: 0.12)
                    for rx in [10, 22, 34, 46] as [CGFloat] {
                        Art.line(Art.shade(C.orange, -0.3), 1.6, P(rx, -2), P(rx, -17.5))
                        Art.line(Art.shade(C.orange, 0.25).withAlphaComponent(0.6), 0.6, P(rx + 1, -2), P(rx + 1, -17.5))
                    }
                    Art.line(Art.shade(C.orange, -0.4), 1.8, P(-1, -19.5), P(55, -20.5))
                    Art.line(Art.rgb(0.2, 0.2, 0.22), 1.6, P(-1.5, -19), P(-1.5 - 6 * tilt, -2 + 2 * tilt))
                }

                // cab
                let cab = Art.roundedPoly([P(-29, -12), P(-29, -42), P(-13, -43), P(-7, -40), P(0, -25), P(1, -12)], radius: 3)
                Art.lit(cab, C.truckBlue, light: 0.3, dark: 0.35)
                Art.gloss(cab, strength: 0.15)
                let win = Art.roundedPoly([P(-25, -27), P(-25, -39), P(-13, -40), P(-8, -37), P(-3, -27)], radius: 2)
                Art.vFill(win, Art.rgb(0.55, 0.74, 0.9), Art.rgb(0.10, 0.16, 0.26))
                Art.clipped(win) {
                    Art.oval(P(-15, -32), 2.4).fill(with: C.skin)
                    Art.rr(NSRect(x: -19, y: -30, width: 8, height: 6), 2.5).fill(with: Art.rgb(0.25, 0.3, 0.38))
                    let shine = NSBezierPath()
                    shine.move(to: P(-14, -42)); shine.line(to: P(-9, -42)); shine.line(to: P(-17, -25)); shine.line(to: P(-22, -25)); shine.close()
                    shine.fill(with: NSColor.white.withAlphaComponent(0.18))
                }
                Art.line(Art.shade(C.truckBlue, -0.45), 0.7, P(-27, -26), P(-27, -13))
                Art.line(Art.shade(C.truckBlue, -0.45), 0.7, P(-27, -26), P(-2, -26))
                Art.rr(NSRect(x: -22, y: -23, width: 4, height: 1.2), 0.5).fill(with: Art.rgb(0.8, 0.82, 0.86))
                Art.line(Art.rgb(0.25, 0.25, 0.27), 1, P(-3, -36), P(3, -37))
                Art.rr(NSRect(x: 2, y: -39.5, width: 2.2, height: 4.5), 0.8).fill(with: Art.rgb(0.2, 0.2, 0.22))
                Art.taper(P(-31, -14), P(-31, -46), 2.4, 2).fill(with: Art.rgb(0.55, 0.56, 0.6))
                Art.lit(Art.rr(NSRect(x: -3, y: -17, width: 5, height: 6), 1.5), Art.rgb(0.6, 0.62, 0.66))
                Art.rr(NSRect(x: -4, y: -12.5, width: 7, height: 3.5), 1.5).fill(with: Art.rgb(0.15, 0.15, 0.17))
                Art.oval(P(0.2, -20), 1.6).fill(with: Art.rgb(1, 0.95, 0.8))
                Art.glow(P(0.5, -20), radius: 6, color: C.lamp.withAlphaComponent(0.6), core: 0.2)
                // tail light (rear of the chassis); white while reversing
                Art.oval(P(-84, -18), 1.3).fill(with: reversing ? Art.rgb(1, 1, 0.95) : Art.rgb(0.9, 0.1, 0.1))
                Art.glow(P(-84, -18), radius: reversing ? 10 : 5,
                         color: (reversing ? Art.rgb(1, 1, 0.9) : Art.rgb(1, 0.1, 0.1)).withAlphaComponent(0.5))
            }
            for (wx, r) in [(-14, 7.8), (-60, 7.8), (-73, 7.8)] as [(CGFloat, CGFloat)] {
                wheel(P(wx, -r), r: r, turn: turn)
            }
            let fender = NSBezierPath()
            fender.appendArc(withCenter: P(-14, -7.8), radius: 9.6, startAngle: 180, endAngle: 0, clockwise: false)
            fender.lineWidth = 2; Art.rgb(0.12, 0.12, 0.14).setStroke(); fender.stroke()
        }
    }

    private func wheel(_ c: NSPoint, r: CGFloat, turn: CGFloat) {
        let tire = Art.oval(c, r)
        Art.vFill(tire, Art.rgb(0.22, 0.22, 0.24), Art.rgb(0.05, 0.05, 0.06))
        let rim = Art.oval(c, r * 0.55)
        Art.vFill(rim, Art.rgb(0.78, 0.79, 0.82), Art.rgb(0.4, 0.41, 0.44))
        for i in 0..<5 {
            let a = Double(turn) + Double(i) * 2 * .pi / 5
            Art.oval(add(c, dir(a), r * 0.33), r * 0.07).fill(with: Art.rgb(0.3, 0.3, 0.32))
        }
        Art.oval(c, r * 0.16).fill(with: Art.rgb(0.55, 0.56, 0.6))
    }

    // MARK: Roller

    func rollerX(t: Double, front: CGFloat) -> CGFloat {
        let k = Art.keys(t / 8, [(0, [0]), (0.45, [1]), (0.55, [1]), (0.95, [0])])[0]
        return front - 152 + 40 * CGFloat(k)
    }

    func drawRoller(x: CGFloat, y: CGFloat, turn: CGFloat, scale s: CGFloat) {
        Art.groundShadow(x: x, y: y, width: 70 * s)
        Art.at(P(x, y), scale: s) {
            // rear tire
            wheel(P(-19, -9), r: 9, turn: turn * 11 / 9)
            // body
            let body = Art.roundedPoly([P(-31, -9), P(-31, -27), P(-17, -29), P(3, -27), P(8, -15), P(5, -9)], radius: 3)
            Art.lit(body, C.yellow, light: 0.28, dark: 0.32)
            Art.gloss(body, strength: 0.15)
            for gx in [-27, -24, -21] as [CGFloat] {
                Art.line(Art.shade(C.yellowDark, -0.4).withAlphaComponent(0.7), 0.8, P(gx, -24), P(gx, -15))
            }
            // canopy and operator
            Art.line(Art.rgb(0.22, 0.22, 0.24), 1.6, P(-25, -28), P(-25, -51))
            Art.line(Art.rgb(0.22, 0.22, 0.24), 1.6, P(-3, -27), P(-3, -51))
            let roof = Art.rr(NSRect(x: -28, y: -54, width: 29, height: 3.5), 1.5)
            Art.lit(roof, C.yellowDark)
            Art.rr(NSRect(x: -19.5, y: -40, width: 8, height: 12), 3).fill(with: Art.shade(C.orange, -0.05))
            Art.line(NSColor.white.withAlphaComponent(0.7), 0.8, P(-19, -35), P(-12, -35))
            Art.oval(P(-15.5, -43), 2.8).fill(with: C.skin)
            let hat = NSBezierPath(); hat.appendArc(withCenter: P(-15.5, -43.6), radius: 3.2, startAngle: 180, endAngle: 0, clockwise: false)
            hat.close(); Art.lit(hat, C.yellow)
            Art.line(Art.shade(C.orange, -0.1), 2, P(-13, -37), P(-8, -33), P(-5, -34))
            Art.line(Art.rgb(0.18, 0.18, 0.2), 1.2, P(-4, -28), P(-6, -34))
            Art.line(Art.rgb(0.18, 0.18, 0.2), 1.2, P(-8, -34.5), P(-3.5, -33.5))
            // beacon
            let pulse = 0.5 + 0.5 * sin(t * 7)
            Art.glow(P(-14, -56), radius: 10, color: C.orange.withAlphaComponent(0.25 + 0.35 * pulse))
            let dome = NSBezierPath(); dome.appendArc(withCenter: P(-14, -54), radius: 2.2, startAngle: 180, endAngle: 0, clockwise: false)
            dome.close(); dome.fill(with: Art.mix(C.orange, .white, 0.4 * pulse))
            // drum yoke and drum
            let yoke = Art.roundedPoly([P(3, -14), P(6, -25), P(30, -25), P(32, -14)], radius: 3)
            Art.lit(yoke, C.yellowDark, light: 0.25, dark: 0.3)
            let drum = Art.oval(P(18, -11), 11)
            Art.vFill(drum, stops: [(Art.rgb(0.52, 0.54, 0.57), 0), (Art.rgb(0.86, 0.88, 0.9), 0.35), (Art.rgb(0.3, 0.31, 0.34), 1)])
            Art.clipped(drum) {
                for i in 0..<3 {
                    let a = Double(turn) + Double(i) * .pi / 3
                    let d = dir(a)
                    Art.line(Art.rgb(0.2, 0.2, 0.22, 0.35), 1, add(P(18, -11), d, -11), add(P(18, -11), d, 11))
                }
            }
            Art.oval(P(18, -11), 5).fill(with: C.yellowDark)
            Art.oval(P(18, -11), 2).fill(with: Art.rgb(0.25, 0.25, 0.27))
        }
    }

    // MARK: Worker

    /// Shovel cycle keyframes: (lean, blade x, blade y, back hand x, back hand y), relative to the feet.
    func workerPose(t: Double) -> (lean: CGFloat, blade: NSPoint, hand: NSPoint) {
        let k = Art.keys(t / Self.shovelPeriod, [
            (0.00, [0.05, 17, -8, 5, -24]),
            (0.28, [0.30, 18, 3, 9, -17]),
            (0.42, [0.24, 15, 1, 5, -15]),
            (0.64, [-0.12, -6, -27, 1, -19]),
            (0.80, [0.00, 10, -16, 3, -22]),
        ])
        return (CGFloat(k[0]), P(CGFloat(k[1]), CGFloat(k[2])), P(CGFloat(k[3]), CGFloat(k[4])))
    }

    func drawWorker(x: CGFloat, y: CGFloat, t: Double, working: Bool, waving: Bool) {
        Art.groundShadow(x: x + 2, y: y, width: 22)
        Art.at(P(x, y)) {
            let pose = working ? workerPose(t: t) : (lean: 0.02, blade: P(15, 0), hand: P(13, -12))
            let hip = P(0, -13)
            let sh = P(hip.x + 10 * sin(pose.lean), hip.y - 10 * cos(pose.lean))
            let front = lerpP(pose.hand, pose.blade, 0.36)
            if !waving {
                drawShovel(hand: pose.hand, blade: pose.blade)
                Art.limb(P(sh.x - 1, sh.y + 1), pose.hand, l1: 6.5, l2: 6.5, bend: 1, width: 2.4, color: Art.rgb(0.2, 0.26, 0.4), end: 1.3)
            }
            drawWorkerFigure(hip: hip, shoulder: sh, footA: P(-3.5, 0), footB: P(4, 0), lean: pose.lean)
            if waving {
                let a = -2.0 + 0.45 * sin(t * 7)
                let hand = add(sh, dir(a), 12)
                Art.limb(P(sh.x + 1, sh.y + 1), hand, l1: 6.5, l2: 6.5, bend: -1, width: 2.4, color: Art.rgb(0.2, 0.26, 0.4), end: 1.4)
                Art.oval(hand, 1.4).fill(with: C.skin)
                Art.limb(P(sh.x + 1, sh.y + 1), P(sh.x + 2, sh.y + 11), l1: 6.5, l2: 6.5, bend: 1, width: 2.4, color: Art.rgb(0.2, 0.26, 0.4), end: 1.2)
            } else {
                Art.limb(P(sh.x + 1, sh.y + 1), front, l1: 6.5, l2: 6.5, bend: 1, width: 2.4, color: Art.rgb(0.24, 0.3, 0.45), end: 1.3)
                Art.oval(front, 1.3).fill(with: Art.rgb(0.35, 0.25, 0.15))
            }
        }
    }

    private func drawShovel(hand: NSPoint, blade: NSPoint) {
        let dx = blade.x - hand.x, dy = blade.y - hand.y
        let len = max(0.01, hypot(dx, dy))
        let u = P(dx / len, dy / len)
        let grip = add(hand, u, -2.5)
        Art.line(Art.shade(C.wood, -0.1), 1.5, grip, blade)
        Art.line(Art.shade(C.wood, -0.35), 2.6, add(grip, P(-u.y, u.x), -1.6), add(grip, P(-u.y, u.x), 1.6))
        Art.at(blade, rotate: atan2(dy, dx)) {
            let b = Art.roundedPoly([P(-1, -2.6), P(5, -2.3), P(7, 0), P(5, 2.3), P(-1, 2.6)], radius: 1)
            Art.vFill(b, Art.rgb(0.75, 0.77, 0.8), Art.rgb(0.38, 0.4, 0.44))
        }
    }

    /// Body with hard hat and hi-vis vest. Feet positions are relative to the ground point.
    func drawWorkerFigure(hip: NSPoint, shoulder sh: NSPoint, footA: NSPoint, footB: NSPoint, lean: CGFloat) {
        let boot = Art.rgb(0.28, 0.2, 0.13)
        Art.limb(hip, footA, l1: 7, l2: 7, bend: -1, width: 2.8, color: Art.shade(C.jeans, -0.15))
        Art.rr(NSRect(x: footA.x - 1.6, y: footA.y - 2, width: 4.6, height: 2.2), 1).fill(with: boot)
        Art.limb(hip, footB, l1: 7, l2: 7, bend: -1, width: 2.8, color: C.jeans)
        Art.rr(NSRect(x: footB.x - 1.6, y: footB.y - 2, width: 4.6, height: 2.2), 1).fill(with: boot)

        Art.at(hip, rotate: lean) {
            let torso = Art.roundedPoly([P(-3.6, 1), P(-3.8, -10.5), P(3.4, -11), P(4.2, 1)], radius: 2.2)
            Art.hFill(torso, Art.shade(C.orange, 0.12), Art.shade(C.orange, -0.25))
            Art.clipped(torso) {
                Art.vFill(NSBezierPath(rect: NSRect(x: -5, y: -6.2, width: 10, height: 1.3)), Art.rgb(0.95, 0.95, 0.9), Art.rgb(0.7, 0.72, 0.72))
                Art.vFill(NSBezierPath(rect: NSRect(x: -5, y: -2.8, width: 10, height: 1.3)), Art.rgb(0.95, 0.95, 0.9), Art.rgb(0.7, 0.72, 0.72))
            }
            Art.rr(NSRect(x: -3.6, y: 0, width: 7.8, height: 1.6), 0.6).fill(with: Art.rgb(0.2, 0.17, 0.14))
            // head and hard hat
            Art.rr(NSRect(x: -0.6, y: -12.6, width: 2.6, height: 2), 0.8).fill(with: Art.shade(C.skin, -0.15))
            let head = Art.oval(P(0.8, -15.6), 3.1, 3.3)
            Art.hFill(head, C.skin, Art.shade(C.skin, -0.2))
            Art.oval(P(3, -15.8), 0.45).fill(with: Art.rgb(0.15, 0.1, 0.08))
            let hat = NSBezierPath()
            hat.appendArc(withCenter: P(0.6, -16.6), radius: 3.6, startAngle: 180, endAngle: 0, clockwise: false)
            hat.close()
            Art.lit(hat, C.yellow, light: 0.35, dark: 0.15)
            Art.rr(NSRect(x: -3.4, y: -17, width: 8.6, height: 1.3), 0.6).fill(with: Art.shade(C.yellow, -0.15))
        }
    }

    // MARK: Car (road finished)

    func drawCar(x: CGFloat, y: CGFloat) {
        Art.groundShadow(x: x, y: y, width: 36)
        Art.at(P(x, y)) {
            Art.beam(from: P(16, -7), to: P(70, -1), startWidth: 2, endWidth: 18, color: C.lamp.withAlphaComponent(0.16))
            let body = Art.roundedPoly([P(-17, -3), P(-17, -9), P(-10, -10.5), P(-5, -16.5), P(6, -16.5), P(11, -10.5),
                                        P(17, -9), P(17, -3)], radius: 3)
            Art.lit(body, Art.rgb(0.86, 0.16, 0.16), light: 0.3, dark: 0.35)
            Art.gloss(body)
            let w1 = Art.roundedPoly([P(-8, -10.5), P(-4.5, -15), P(-0.5, -15), P(-0.5, -10.5)], radius: 1)
            let w2 = Art.roundedPoly([P(0.8, -10.5), P(0.8, -15), P(5, -15), P(8.5, -10.5)], radius: 1)
            for w in [w1, w2] { Art.vFill(w, Art.rgb(0.6, 0.78, 0.92), Art.rgb(0.12, 0.2, 0.3)) }
            Art.oval(P(16, -7), 1.2).fill(with: Art.rgb(1, 0.95, 0.8))
            Art.oval(P(-16.5, -7), 1).fill(with: Art.rgb(1, 0.15, 0.1))
            wheel(P(-9.5, -3.6), r: 3.8, turn: x / 3.8)
            wheel(P(9.5, -3.6), r: 3.8, turn: x / 3.8)
        }
    }
}

// MARK: - Break: the worker goes to lunch

extension RoadScenario {
    func drawRestScene(alpha: Double) {
        let gy = groundY
        let hasRoad = project != nil
        if hasRoad {
            drawSite(alpha: alpha, working: false, resting: true)
        } else {
            withAlpha(alpha) {
                drawBackdrop(scroll: 0)
                drawGround(scroll: 0, front: bounds.width, startX: 0, gravelBase: false)
                drawForegroundGrass(scroll: 0)
            }
        }

        let shopX = bounds.width - 150
        let doorX = shopX + 85
        let siteX = hasRoad ? workerX : 40
        let p = progress

        var walkerX: CGFloat? = nil
        var facingLeft = false
        var cup = false
        if p < 0.13 {
            walkerX = siteX + (doorX - siteX) * smooth01(p / 0.13)
        } else if p >= 0.87 {
            walkerX = doorX + (siteX - doorX) * smooth01((p - 0.87) / 0.13)
            facingLeft = true; cup = true
        }
        let inside = walkerX == nil
        let doorOpen = walkerX.map { abs($0 - doorX) < 8 } ?? false
        let eatK = max(0, min(1, (p - 0.13) / 0.74))

        withAlpha(alpha) {
            drawBurgerShop(x: shopX, y: gy + 2, inside: inside, doorOpen: doorOpen, eatK: eatK)
            if let wx = walkerX {
                let moving = (p < 0.13 && p > 0.001) || (p >= 0.87 && p < 0.999)
                drawWalker(x: wx, y: laneY, t: t, moving: moving, facingLeft: facingLeft, cup: cup)
            }
            drawForegroundGrass(scroll: hasRoad ? sceneScroll : 0)
        }
    }

    func drawBurgerShop(x: CGFloat, y: CGFloat, inside: Bool, doorOpen: Bool, eatK: Double) {
        let w: CGFloat = 120, h: CGFloat = 40
        let warm = Art.rgb(1, 0.8, 0.45)
        // light spilling onto the street
        Art.glow(P(x + 40, y + 4), radius: 70, color: warm.withAlphaComponent(0.22), squash: 0.18, core: 0.2)
        Art.vFill(NSBezierPath(rect: NSRect(x: x - 12, y: y - 2, width: w + 20, height: 4)), Art.rgb(0.5, 0.5, 0.52), Art.rgb(0.3, 0.3, 0.32))

        // building with brick texture
        let wall = NSRect(x: x, y: y - h - 2, width: w, height: h)
        Art.vFill(NSBezierPath(rect: wall), Art.shade(C.brick, 0.05), Art.shade(C.brick, -0.35))
        Art.clipped(NSBezierPath(rect: wall)) {
            var row = 0
            var by = wall.minY + 3
            while by < wall.maxY {
                Art.line(NSColor.black.withAlphaComponent(0.18), 0.5, P(wall.minX, by), P(wall.maxX, by))
                var bx = wall.minX + (row % 2 == 0 ? 0 : 4)
                while bx < wall.maxX {
                    Art.line(NSColor.black.withAlphaComponent(0.14), 0.5, P(bx, by - 3), P(bx, by))
                    bx += 8
                }
                by += 3; row += 1
            }
        }
        Art.lit(Art.rr(NSRect(x: x - 2, y: wall.minY - 3, width: w + 4, height: 4), 1), Art.rgb(0.35, 0.12, 0.1))

        // window with the dining room inside
        let win = NSRect(x: x + 8, y: y - 28, width: 64, height: 22)
        let glass = Art.rr(win, 2)
        Art.vFill(glass, Art.rgb(1, 0.88, 0.62), Art.rgb(0.95, 0.66, 0.35))
        Art.clipped(glass) {
            Art.rr(NSRect(x: win.minX + 30, y: win.minY + 2, width: 26, height: 7), 1).fill(with: Art.rgb(0.25, 0.18, 0.14))
            for i in 0..<3 {
                Art.line(Art.rgb(1, 0.9, 0.6, 0.8), 0.6, P(win.minX + 33, win.minY + 4 + CGFloat(i) * 1.8),
                         P(win.minX + 33 + 10 + hash01(i) * 8, win.minY + 4 + CGFloat(i) * 1.8))
            }
            Art.glow(P(win.minX + 16, win.minY + 3), radius: 10, color: Art.rgb(1, 0.95, 0.8, 0.6))
            Art.vFill(NSBezierPath(rect: NSRect(x: win.minX, y: win.maxY - 6, width: win.width, height: 6)),
                      Art.rgb(0.55, 0.33, 0.17), Art.rgb(0.35, 0.2, 0.1))
            if inside {
                let hx = win.minX + 22
                let chew = CGFloat(sin(t * 7)) * 0.5
                Art.at(P(hx, win.maxY - 5), scale: 0.85) {
                    let torso = Art.rr(NSRect(x: -4, y: -9, width: 8, height: 9), 2.5)
                    Art.hFill(torso, Art.shade(C.orange, 0.1), Art.shade(C.orange, -0.25))
                    Art.oval(P(0.5, -12.5 + chew), 3.1, 3.3).fill(with: C.skin)
                    let hat = NSBezierPath()
                    hat.appendArc(withCenter: P(0.3, -13.5 + chew), radius: 3.6, startAngle: 180, endAngle: 0, clockwise: false)
                    hat.close(); Art.lit(hat, C.yellow)
                    Art.line(Art.shade(C.orange, -0.1), 2.2, P(2, -7), P(6, -9))
                }
                drawBurger(at: P(hx + 9, win.maxY - 10), scale: 0.95, left: 1 - eatK * 0.9)
                Art.rr(NSRect(x: win.minX + 46, y: win.maxY - 13, width: 4, height: 7), 0.8).fill(with: Art.rgb(0.9, 0.15, 0.15))
                Art.line(.white, 0.7, P(win.minX + 48, win.maxY - 13), P(win.minX + 49, win.maxY - 16))
            }
            let shine = NSBezierPath()
            shine.move(to: P(win.minX + 8, win.minY)); shine.line(to: P(win.minX + 18, win.minY))
            shine.line(to: P(win.minX + 6, win.maxY)); shine.line(to: P(win.minX - 4, win.maxY)); shine.close()
            shine.fill(with: NSColor.white.withAlphaComponent(0.14))
        }
        let frame = glass.copy() as! NSBezierPath
        frame.lineWidth = 1.4; Art.rgb(0.25, 0.12, 0.1).setStroke(); frame.stroke()
        Art.line(Art.rgb(0.25, 0.12, 0.1), 1, P(win.midX, win.minY), P(win.midX, win.maxY))

        // striped awning with a scalloped edge
        let awTop = y - h - 2, awH: CGFloat = 8
        let aw = NSRect(x: x - 4, y: awTop, width: w + 8, height: awH)
        for i in 0..<13 {
            let sx = aw.minX + CGFloat(i) * aw.width / 13
            let stripe = NSBezierPath(rect: NSRect(x: sx, y: aw.minY, width: aw.width / 13 + 0.3, height: awH))
            stripe.append(Art.oval(P(sx + aw.width / 26, aw.maxY), aw.width / 26, 2.6))
            Art.vFill(stripe, i % 2 == 0 ? Art.rgb(0.95, 0.25, 0.2) : Art.rgb(0.98, 0.95, 0.88),
                      i % 2 == 0 ? Art.rgb(0.7, 0.12, 0.1) : Art.rgb(0.8, 0.76, 0.7))
        }
        Art.vFill(NSBezierPath(rect: NSRect(x: aw.minX, y: aw.maxY + 2, width: aw.width, height: 3)),
                  NSColor.black.withAlphaComponent(0.3), NSColor.black.withAlphaComponent(0))

        // door
        let door = NSRect(x: x + 80, y: y - 29, width: 15, height: 27)
        let dr = Art.rr(door, 1.5)
        if doorOpen {
            Art.vFill(dr, Art.rgb(1, 0.92, 0.7), Art.rgb(1, 0.75, 0.45))
            Art.lit(Art.rr(NSRect(x: door.minX, y: door.minY, width: 4, height: door.height), 1), Art.rgb(0.24, 0.32, 0.42))
        } else {
            Art.lit(dr, Art.rgb(0.24, 0.32, 0.42))
            Art.vFill(Art.rr(NSRect(x: door.minX + 2.5, y: door.minY + 3, width: 10, height: 11), 1), Art.rgb(1, 0.88, 0.6), Art.rgb(0.95, 0.68, 0.38))
            Art.oval(P(door.maxX - 3, door.midY + 3), 0.9).fill(with: Art.rgb(0.9, 0.85, 0.6))
        }

        // pole with a glowing neon sign
        Art.line(Art.rgb(0.45, 0.46, 0.5), 1.8, P(x - 12, y), P(x - 12, y - 52))
        let sign = NSRect(x: x - 38, y: y - 69, width: 52, height: 16)
        let flicker = sin(t * 3) > -0.92
        Art.glow(P(sign.midX, sign.midY), radius: 40, color: Art.rgb(1, 0.8, 0.2, flicker ? 0.22 : 0.04), squash: 0.5)
        let board = Art.rr(sign, 4)
        Art.vFill(board, Art.rgb(0.55, 0.1, 0.08), Art.rgb(0.32, 0.05, 0.04))
        let border = Art.rr(sign.insetBy(dx: 1.2, dy: 1.2), 3)
        border.lineWidth = 0.8; Art.rgb(1, 0.8, 0.3, flicker ? 0.9 : 0.3).setStroke(); border.stroke()
        text("BURGER", at: P(sign.midX + 5, sign.midY), size: 8, weight: .black,
             color: flicker ? Art.rgb(1, 0.88, 0.35) : Art.rgb(0.55, 0.45, 0.15))
        drawBurger(at: P(sign.minX + 8, sign.midY), scale: 0.75, left: 1)

        if inside && sin(t * 1.3) > 0.2 {
            let b = NSRect(x: win.minX + 14, y: awTop - 18, width: 32, height: 13)
            let bubble = Art.rr(b, 6.5)
            bubble.append({ let tl = NSBezierPath(); tl.move(to: P(b.minX + 8, b.maxY - 1)); tl.line(to: P(b.minX + 14, b.maxY - 1))
                tl.line(to: P(b.minX + 7, b.maxY + 5)); tl.close(); return tl }())
            Art.vFill(bubble, .white, Art.rgb(0.88, 0.88, 0.9))
            text("yum!", at: P(b.midX, b.midY), size: 8, weight: .heavy, color: Art.rgb(0.15, 0.1, 0.1))
        }
    }

    /// Burger; `left` = how much is left (1 = whole).
    func drawBurger(at c: NSPoint, scale s: CGFloat, left: Double) {
        Art.at(c, scale: s) {
            Art.clipped(NSBezierPath(rect: NSRect(x: -6, y: -8, width: 12 * CGFloat(left), height: 16))) {
                let bun = Art.rgb(0.9, 0.6, 0.27)
                let top = NSBezierPath()
                top.appendArc(withCenter: P(0, -0.6), radius: 5, startAngle: 180, endAngle: 0, clockwise: false)
                top.close(); Art.lit(top, bun, light: 0.25, dark: 0.15)
                for (sx, sy) in [(-2.0, -3.4), (0.8, -4.0), (2.6, -2.4)] as [(CGFloat, CGFloat)] {
                    Art.oval(P(sx, sy), 0.45, 0.3).fill(with: Art.rgb(1, 0.95, 0.8))
                }
                Art.smooth([P(-5.4, -0.4), P(-3, 0.6), P(0, -0.2), P(3, 0.7), P(5.4, -0.4)]).fill(with: Art.rgb(0.3, 0.75, 0.25))
                Art.rr(NSRect(x: -5.2, y: 0.2, width: 10.4, height: 2.2), 1).fill(with: Art.rgb(0.42, 0.22, 0.12))
                Art.rr(NSRect(x: -5.4, y: 0, width: 10.8, height: 0.8), 0.4).fill(with: Art.rgb(1, 0.78, 0.2))
                Art.lit(Art.rr(NSRect(x: -5, y: 2.4, width: 10, height: 2.4), 1.2), bun, light: 0.15, dark: 0.25)
            }
        }
    }

    /// Worker walking (no shovel), optionally holding a cup.
    func drawWalker(x: CGFloat, y: CGFloat, t: Double, moving: Bool, facingLeft: Bool, cup: Bool) {
        Art.groundShadow(x: x, y: y, width: 18)
        Art.at(P(x, y), mirror: facingLeft) {
            let ph = moving ? t * 9 : 0
            let stride: CGFloat = 4.5
            let fa = P(stride * CGFloat(sin(ph)), -max(0, 2 * CGFloat(cos(ph))))
            let fb = P(-stride * CGFloat(sin(ph)), -max(0, -2 * CGFloat(cos(ph))))
            let bob = moving ? CGFloat(abs(sin(ph))) * -0.8 : 0
            let hip = P(0, -13 + bob)
            let sh = P(0.6, -23 + bob)
            let swing = CGFloat(sin(ph)) * 4
            Art.limb(P(sh.x - 1, sh.y + 1), P(sh.x - swing, sh.y + 11), l1: 6.5, l2: 6.5, bend: 1, width: 2.4,
                     color: Art.rgb(0.2, 0.26, 0.4), end: 1.2)
            drawWorkerFigure(hip: hip, shoulder: sh, footA: fa, footB: fb, lean: 0.05)
            let hand = cup ? P(sh.x + 6, sh.y + 6) : P(sh.x + swing, sh.y + 11)
            Art.limb(P(sh.x + 1, sh.y + 1), hand, l1: 6.5, l2: 6.5, bend: 1, width: 2.4, color: Art.rgb(0.24, 0.3, 0.45), end: 1.3)
            if cup {
                let c = Art.roundedPoly([P(hand.x - 1.6, hand.y - 5.5), P(hand.x + 2.4, hand.y - 5.5), P(hand.x + 1.8, hand.y + 1), P(hand.x - 1, hand.y + 1)], radius: 0.6)
                Art.hFill(c, Art.rgb(0.95, 0.2, 0.2), Art.rgb(0.7, 0.1, 0.1))
                Art.line(.white, 0.6, P(hand.x - 1.4, hand.y - 3), P(hand.x + 2.2, hand.y - 3))
                Art.line(.white, 0.7, P(hand.x + 0.5, hand.y - 5.5), P(hand.x + 1.6, hand.y - 9))
            }
        }
    }
}
