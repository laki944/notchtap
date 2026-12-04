import AppKit

private enum Col {
    static let scrub = Art.rgb(0.20, 0.60, 0.62)
    static let scrubDark = Art.rgb(0.12, 0.42, 0.45)
    static let nurse = Art.rgb(0.60, 0.44, 0.78)
    static let nurseDark = Art.rgb(0.42, 0.29, 0.58)
    static let mask = Art.rgb(0.78, 0.90, 0.95)
    static let glove = Art.rgb(0.62, 0.82, 0.97)
    static let skin = Art.rgb(0.92, 0.73, 0.57)
    static let hair = Art.rgb(0.33, 0.21, 0.12)
    static let drape = Art.rgb(0.24, 0.55, 0.47)
    static let steel = Art.rgb(0.66, 0.69, 0.72)
    static let steelDark = Art.rgb(0.36, 0.39, 0.42)
    static let ecg = Art.rgb(0.35, 1, 0.55)
    static let lamp = Art.rgb(1, 0.96, 0.84)
}

private func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }
private func lerpP(_ a: NSPoint, _ b: NSPoint, _ k: CGFloat) -> NSPoint { P(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k) }

extension DoctorScenario {
    enum DoctorPose { case prep, operate, stitch, wave, away }

    // MARK: Layout (y grows downward)

    var floorY: CGFloat { bounds.height - 6 }
    var tableTop: CGFloat { floorY - 20 }
    var drapeTop: CGFloat { tableTop - 12 }
    var docX: CGFloat { bounds.midX + 8 }
    var nurseX: CGFloat { bounds.midX + 98 }
    var zone: NSPoint { P(bounds.midX + 6, drapeTop + 1) }
    var coffeeX: CGFloat { bounds.width - 60 }
    var shoulderY: CGFloat { floorY - 37 }

    var isDrinking: Bool { phase == .rest && progress >= 0.12 && progress < 0.88 }

    /// One surgery cycle: cut, look up and take a new instrument from the nurse, go back to work.
    static let opPeriod = 7.0
    private var opPhase: Double { (t / Self.opPeriod).truncatingRemainder(dividingBy: 1) }

    /// Hand targets, body lean and head turn for each pose, keyframed so motion eases in and out.
    private func rig(_ pose: DoctorPose) -> (lh: NSPoint, rh: NSPoint, lean: CGFloat, look: CGFloat) {
        let fy = floorY, z = zone
        switch pose {
        case .prep:
            // scrubbing hands in small circles, glancing around
            let a = t * 7
            let rh = P(docX + 2 + 3 * CGFloat(cos(a)), fy - 46 + 2 * CGFloat(sin(a)))
            let lh = P(docX - 3 - 3 * CGFloat(cos(a)), fy - 46 - 2 * CGFloat(sin(a)))
            return (lh, rh, 0.03 * CGFloat(sin(t * 0.9)), CGFloat(sin(t * 0.6)))
        case .operate:
            let u = opPhase
            let r = Art.keys(u, [(0, [-8, -2]), (0.15, [0, -1]), (0.3, [8, -2]), (0.38, [6, -13]),
                                 (0.48, [17, -9]), (0.58, [17, -9]), (0.66, [4, -11]), (0.74, [-6, -3]), (0.86, [1, -4])])
            let l = Art.keys(u, [(0, [-9, -3]), (0.34, [-9, -3]), (0.42, [-5, -11]), (0.62, [-5, -11]), (0.7, [-9, -3])])
            let m = Art.keys(u, [(0, [-0.15, 0]), (0.33, [-0.15, 0]), (0.42, [-0.02, 1]), (0.6, [-0.02, 1]), (0.68, [-0.15, 0])])
            let working = u < 0.33 || u > 0.72
            let jit = working ? CGFloat(sin(t * 11)) * 0.7 : 0
            return (P(z.x + CGFloat(l[0]) + CGFloat(sin(t * 1.3)), z.y + CGFloat(l[1])),
                    P(z.x + CGFloat(r[0]), z.y + CGFloat(r[1]) + jit), CGFloat(m[0]), CGFloat(m[1]))
        case .stitch:
            // needle in, loop up high, pull the thread tight
            let r = Art.keys(t / 2.2, [(0, [-2, 0]), (0.2, [2, 1]), (0.4, [6, -6]), (0.6, [11, -16]), (0.75, [7, -10]), (0.9, [0, -2])])
            let lean = CGFloat(Art.keys(t / 2.2, [(0, [-0.15]), (0.55, [-0.06]), (0.85, [-0.15])])[0])
            return (P(z.x - 7, z.y - 2 + CGFloat(sin(t * 2.8)) * 0.6), P(z.x + CGFloat(r[0]), z.y + CGFloat(r[1])), lean, 0)
        case .wave:
            let a = -2.0 + 0.45 * sin(t * 7)
            return (P(docX - 6, fy - 25), P(docX + 5 + 11 * CGFloat(cos(a)), shoulderY + 11 * CGFloat(sin(a))), 0.04, -0.6)
        case .away:
            return (.zero, .zero, 0, 0)
        }
    }

    func toolTip() -> NSPoint {
        let rh = rig(.operate).rh
        return P(rh.x + 3, rh.y + 3)
    }

    var cupPosition: NSPoint {
        let x = coffeeX - 22
        let sip = Art.keys(t / 5, [(0, [0]), (0.35, [0]), (0.5, [1]), (0.75, [1]), (0.9, [0])])[0]
        return lerpP(P(x + 6, floorY - 28), P(x + 4, floorY - 44), CGFloat(sip))
    }

    // MARK: Operating room

    func drawRoom(lamp: CGFloat) {
        let w = bounds.width, top = dropTop, fy = floorY
        // walls: tiled, cool teal, darker toward the top so the UI stays readable
        let wall = NSBezierPath(rect: NSRect(x: 0, y: top, width: w, height: fy - top))
        Art.vFill(wall, stops: [(Art.rgb(0, 0, 0, 0), 0), (Art.rgb(0.05, 0.11, 0.13), 0.35), (Art.rgb(0.09, 0.17, 0.19), 1)])
        Art.clipped(wall) {
            var y = fy - 8
            while y > top + 20 { Art.line(NSColor.white.withAlphaComponent(0.025), 0.5, P(0, y), P(w, y)); y -= 9 }
            var x: CGFloat = 4
            while x < w { Art.line(NSColor.white.withAlphaComponent(0.02), 0.5, P(x, top + 20), P(x, fy)); x += 9 }
        }
        Art.vFill(NSBezierPath(rect: NSRect(x: 0, y: fy - 31, width: w, height: 3)), Art.rgb(0.22, 0.42, 0.44, 0.5), Art.rgb(0.1, 0.22, 0.24, 0.5))
        drawWallProps()

        // floor with soft reflections
        let floor = NSBezierPath(rect: NSRect(x: 0, y: fy, width: w, height: bounds.height - fy))
        Art.vFill(floor, Art.rgb(0.20, 0.29, 0.31), Art.rgb(0.10, 0.16, 0.18))
        Art.line(Art.rgb(0.35, 0.5, 0.52, 0.5), 0.8, P(0, fy), P(w, fy))
        if lamp > 0 {
            Art.glow(P(bounds.midX + 4, fy + 2), radius: 110, color: Col.lamp.withAlphaComponent(0.10 * lamp), squash: 0.12)
        }

        guard lamp > 0 else { return }
        // light cone onto the patient
        Art.beam(from: P(bounds.midX + 6, top + 33), to: P(bounds.midX + 6, drapeTop + 2), startWidth: 26, endWidth: 96,
                 color: Col.lamp.withAlphaComponent(0.13 * lamp))
        Art.glow(P(bounds.midX + 6, drapeTop + 2), radius: 60, color: Col.lamp.withAlphaComponent(0.22 * lamp), squash: 0.3)
        drawLampHead(on: lamp)
    }

    private func drawLampHead(on: CGFloat) {
        let top = dropTop, cx = bounds.midX + 6
        // ceiling arm
        Art.line(Col.steelDark, 2.4, P(cx + 48, top), P(cx + 48, top + 10), P(cx + 6, top + 22))
        Art.oval(P(cx + 48, top + 10), 2).fill(with: Col.steel)
        Art.line(Col.steelDark, 2, P(cx + 4, top + 22), P(cx, top + 27))
        // dome
        let dome = Art.smooth([P(cx - 18, top + 33), P(cx - 13, top + 27), P(cx, top + 25), P(cx + 13, top + 27), P(cx + 18, top + 33)])
        dome.close()
        Art.vFill(dome, Art.rgb(0.86, 0.88, 0.9), Art.rgb(0.5, 0.53, 0.57))
        let face = Art.oval(P(cx, top + 33), 18, 2.6)
        Art.vFill(face, Art.mix(Art.rgb(0.45, 0.47, 0.5), Col.lamp, Double(on)), Art.mix(Art.rgb(0.3, 0.32, 0.34), Col.lamp, Double(on) * 0.8))
        if on > 0 {
            for i in 0..<5 {
                let lx = cx - 12 + CGFloat(i) * 6
                Art.glow(P(lx, top + 33), radius: 6, color: Art.rgb(1, 1, 0.95, 0.5 * Double(on)))
                Art.oval(P(lx, top + 33), 1.6, 1).fill(with: Art.rgb(1, 1, 1, Double(on)))
            }
        }
    }

    /// Background detail: anesthesia cart, wall clock with the real time, cabinet.
    private func drawWallProps() {
        let fy = floorY
        // wall clock
        let c = P(bounds.midX - 118, dropTop + 30)
        Art.glow(c, radius: 12, color: NSColor.white.withAlphaComponent(0.04))
        let face = Art.oval(c, 7)
        Art.vFill(face, Art.rgb(0.95, 0.96, 0.97), Art.rgb(0.75, 0.78, 0.8))
        let ring = Art.oval(c, 7); ring.lineWidth = 1.2; Art.rgb(0.3, 0.33, 0.36).setStroke(); ring.stroke()
        let now = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        let mA = Double(now.minute ?? 0) / 60 * 2 * .pi - .pi / 2
        let hA = (Double((now.hour ?? 0) % 12) + Double(now.minute ?? 0) / 60) / 12 * 2 * .pi - .pi / 2
        let sA = Double(now.second ?? 0) / 60 * 2 * .pi - .pi / 2
        Art.line(Art.rgb(0.15, 0.15, 0.17), 1.1, c, P(c.x + 3.6 * CGFloat(cos(hA)), c.y + 3.6 * CGFloat(sin(hA))))
        Art.line(Art.rgb(0.15, 0.15, 0.17), 0.8, c, P(c.x + 5.4 * CGFloat(cos(mA)), c.y + 5.4 * CGFloat(sin(mA))))
        Art.line(Art.rgb(0.85, 0.2, 0.2), 0.4, c, P(c.x + 5.6 * CGFloat(cos(sA)), c.y + 5.6 * CGFloat(sin(sA))))

        // glass-front supply cabinet on the right
        let cab = NSRect(x: bounds.width - 142, y: fy - 58, width: 40, height: 56)
        Art.lit(Art.rr(cab, 2.5), Art.rgb(0.55, 0.6, 0.63), light: 0.1, dark: 0.4)
        for row in 0..<3 {
            let g = NSRect(x: cab.minX + 4, y: cab.minY + 4 + CGFloat(row) * 17, width: cab.width - 8, height: 14)
            Art.vFill(Art.rr(g, 1), Art.rgb(0.18, 0.3, 0.33), Art.rgb(0.1, 0.18, 0.2))
            for k in 0..<4 {
                let bx = g.minX + 3 + CGFloat(k) * 8
                let hue = [Art.rgb(0.9, 0.9, 0.95), Art.rgb(0.5, 0.75, 0.95), Art.rgb(0.95, 0.75, 0.4), Art.rgb(0.7, 0.9, 0.7)][(row + k) % 4]
                Art.rr(NSRect(x: bx, y: g.maxY - 7 - hash01(row * 4 + k) * 3, width: 5, height: 7 + hash01(row * 4 + k) * 3), 1)
                    .fill(with: hue.withAlphaComponent(0.7))
            }
            Art.line(NSColor.white.withAlphaComponent(0.12), 0.8, P(g.minX + 2, g.maxY - 1), P(g.minX + 8, g.minY + 1))
        }

        // anesthesia cart behind the patient's head
        let ax = bounds.midX - 100
        let cart = NSRect(x: ax - 14, y: fy - 40, width: 22, height: 38)
        Art.lit(Art.rr(cart, 2), Art.rgb(0.45, 0.5, 0.55), light: 0.15, dark: 0.4)
        for i in 0..<3 { Art.rr(NSRect(x: cart.minX + 2, y: cart.minY + 14 + CGFloat(i) * 7, width: cart.width - 4, height: 5), 1)
            .fill(with: Art.rgb(0.34, 0.38, 0.42)) }
        Art.rr(NSRect(x: cart.minX + 3, y: cart.minY + 3, width: 8, height: 7), 1.5).fill(with: Art.rgb(0.1, 0.12, 0.14))
        Art.oval(P(cart.minX + 7, cart.minY + 6.5), 2).fill(with: Art.rgb(0.3, 0.9, 0.6, 0.8))
        Art.oval(P(cart.maxX - 4, cart.minY + 6), 2.2).fill(with: Art.rgb(0.8, 0.82, 0.85))
        for wx in [cart.minX + 3, cart.maxX - 3] { Art.oval(P(wx, fy - 1.5), 1.6).fill(with: Art.rgb(0.12, 0.12, 0.14)) }
    }

    func drawOperatingRoom(doctor: DoctorPose, awake: Bool, mask: Bool, incision: CGFloat, stitches: Int, bandage: Bool) {
        drawMonitor(bpm: awake ? 80 : 72)
        drawIV()
        let pose = rig(doctor)
        let lean = pose.lean
        let sway = doctor == .away ? 0 : CGFloat(sin(t * 0.8)) * 1.2
        if doctor != .away { drawDoctorBody(x: docX, legPhase: 0, lean: lean, sway: sway, look: pose.look) }
        drawTable()
        drawPatient(awake: awake, mask: mask, incision: incision, stitches: stitches, bandage: bandage)
        drawNurse(passingTool: doctor == .operate)
        if doctor != .away {
            let sh = shoulders(x: docX, lean: lean, sway: sway)
            let lh = pose.lh, rh = pose.rh
            drawArm(from: sh.0, to: lh, bend: 1)
            drawArm(from: sh.1, to: rh, bend: doctor == .wave ? -1 : 1)
            if doctor == .operate {
                Art.line(Col.steel, 1.2, rh, P(rh.x + 3.5, rh.y + 3))
                Art.line(Art.rgb(0.95, 0.97, 1), 0.6, P(rh.x + 2.5, rh.y + 2.2), P(rh.x + 3.8, rh.y + 3.3))
                Art.line(Col.steelDark, 1, lh, P(lh.x - 2, lh.y + 3.5))
            }
            if doctor == .stitch {
                let thread = Art.smooth([P(zone.x + CGFloat(stitches) * 2.8 - 8, zone.y), P((zone.x + rh.x) / 2, rh.y + 4), rh])
                thread.lineWidth = 0.5; Art.rgb(0.15, 0.15, 0.2, 0.85).setStroke(); thread.stroke()
                Art.line(Col.steel, 0.9, rh, P(rh.x + 2, rh.y + 2.5))
            }
        }
        if !awake && doctor == .away { drawZzz() }
    }

    private func drawTable() {
        let mx = bounds.midX
        Art.groundShadow(x: mx, y: floorY, width: 120, alpha: 0.5)
        let column = Art.rr(NSRect(x: mx - 6, y: tableTop + 4, width: 12, height: floorY - tableTop - 6), 2)
        Art.hFill(column, Art.rgb(0.5, 0.53, 0.56), Art.rgb(0.25, 0.27, 0.3))
        Art.lit(Art.rr(NSRect(x: mx - 24, y: floorY - 4, width: 48, height: 4), 2), Col.steelDark)
        let top = Art.rr(NSRect(x: mx - 80, y: tableTop, width: 160, height: 5), 2.5)
        Art.vFill(top, Art.rgb(0.82, 0.85, 0.88), Art.rgb(0.45, 0.48, 0.52))
        Art.rr(NSRect(x: mx - 78, y: tableTop - 2, width: 156, height: 3), 1.5).fill(with: Art.rgb(0.2, 0.24, 0.3))
    }

    private func drawPatient(awake: Bool, mask: Bool, incision: CGFloat, stitches: Int, bandage: Bool) {
        let mx = bounds.midX
        // pillow and head in profile
        let pillow = Art.rr(NSRect(x: mx - 78, y: tableTop - 8, width: 20, height: 8), 3.5)
        Art.vFill(pillow, Art.rgb(1, 1, 1), Art.rgb(0.78, 0.82, 0.86))
        let head = P(mx - 64, tableTop - 10.5)
        let face = Art.oval(head, 6.2, 6)
        Art.vFill(face, Col.skin, Art.shade(Col.skin, -0.18))
        Art.oval(P(head.x + 5.6, head.y + 0.5), 1.3, 1.1).fill(with: Art.shade(Col.skin, -0.05))
        let hair = NSBezierPath()
        hair.appendArc(withCenter: head, radius: 6.5, startAngle: 95, endAngle: 265, clockwise: false)
        hair.close()
        Art.vFill(hair, Art.shade(Col.hair, 0.15), Art.shade(Col.hair, -0.2))
        if awake {
            Art.oval(P(head.x + 2.2, head.y - 2.4), 0.8).fill(with: Art.rgb(0.1, 0.08, 0.06))
            let smile = NSBezierPath()
            smile.appendArc(withCenter: P(head.x + 3, head.y + 0.6), radius: 2.2, startAngle: -50, endAngle: 60, clockwise: false)
            smile.lineWidth = 0.8; Art.rgb(0.35, 0.15, 0.12).setStroke(); smile.stroke()
            Art.oval(P(head.x + 3.5, head.y + 0.2), 1.2, 0.8).fill(with: Art.rgb(1, 0.5, 0.5, 0.35))
        } else {
            let lid = NSBezierPath()
            lid.appendArc(withCenter: P(head.x + 2.3, head.y - 2.8), radius: 1.2, startAngle: 20, endAngle: 160, clockwise: false)
            lid.lineWidth = 0.7; Art.rgb(0.25, 0.15, 0.1).setStroke(); lid.stroke()
        }
        if mask {
            let m = Art.roundedPoly([P(head.x + 2, head.y - 2), P(head.x + 8, head.y - 1), P(head.x + 8, head.y + 3.5), P(head.x + 2, head.y + 3)], radius: 1.5)
            Art.vFill(m, Art.rgb(0.75, 0.95, 0.85, 0.9), Art.rgb(0.45, 0.75, 0.62, 0.9))
            let tube = Art.smooth([P(head.x + 8, head.y + 1), P(head.x + 12, head.y - 10), P(mx - 88, dropTop + 66), P(mx - 92, floorY - 36)])
            tube.lineWidth = 1.6; Art.rgb(0.55, 0.85, 0.72, 0.55).setStroke(); tube.stroke()
        }
        // drape with soft folds
        let chest = CGFloat(sin(t * (awake ? 1.9 : 1.4))) * 1.0
        let drape = Art.smooth([P(mx - 57, tableTop), P(mx - 57, drapeTop + 3 - chest * 0.5), P(mx - 30, drapeTop - 0.5 - chest), P(mx + 20, drapeTop + 0.5),
                                P(mx + 56, drapeTop - 1), P(mx + 64, drapeTop - 6), P(mx + 73, drapeTop - 3), P(mx + 76, tableTop)])
        drape.close()
        Art.vFill(drape, Art.shade(Col.drape, 0.12), Art.shade(Col.drape, -0.35))
        Art.clipped(drape) {
            for fx in [mx - 40, mx - 12, mx + 30, mx + 50] as [CGFloat] {
                Art.line(Art.shade(Col.drape, -0.4).withAlphaComponent(0.5), 1.2, P(fx, drapeTop + 4), P(fx - 3, tableTop))
                Art.line(Art.shade(Col.drape, 0.3).withAlphaComponent(0.25), 0.7, P(fx + 1.5, drapeTop + 4), P(fx - 1.5, tableTop))
            }
        }
        Art.line(Art.shade(Col.drape, -0.45), 1.5, P(mx - 57, tableTop - 0.5), P(mx + 76, tableTop - 0.5))

        // surgical field
        let z = zone
        if bandage {
            let b = Art.rr(NSRect(x: z.x - 12, y: z.y - 2.8, width: 25, height: 5.6), 1.8)
            Art.vFill(b, Art.rgb(1, 1, 1), Art.rgb(0.82, 0.84, 0.88))
            Art.rr(NSRect(x: z.x - 0.3, y: z.y - 2, width: 1.8, height: 4), 0.4).fill(with: Art.rgb(0.9, 0.15, 0.2))
            Art.rr(NSRect(x: z.x - 1.4, y: z.y - 0.9, width: 4, height: 1.8), 0.4).fill(with: Art.rgb(0.9, 0.15, 0.2))
        } else {
            let field = Art.rr(NSRect(x: z.x - 13, y: z.y - 2, width: 28, height: 4.2), 1)
            Art.vFill(field, Art.shade(Col.skin, 0.05), Art.shade(Col.skin, -0.2))
            Art.line(Art.rgb(0.55, 0.7, 0.85, 0.7), 0.8, P(z.x - 13.5, z.y - 2.2), P(z.x + 15.5, z.y - 2.2))
            if incision > 0 {
                let end = P(z.x - 9 + 18 * incision, z.y + 0.2)
                Art.line(Art.rgb(0.95, 0.4, 0.45, 0.35), 2.2, P(z.x - 9, z.y + 0.2), end)
                Art.line(Art.rgb(0.7, 0.12, 0.2), 0.9, P(z.x - 9, z.y + 0.2), end)
            }
            for i in 0..<min(stitches, 7) {
                let sx = z.x - 8 + CGFloat(i) * 2.8
                Art.line(Art.rgb(0.12, 0.12, 0.18), 0.6, P(sx - 1, z.y - 1.3), P(sx + 1, z.y + 1.6))
                Art.line(Art.rgb(0.12, 0.12, 0.18), 0.6, P(sx + 1, z.y - 1.3), P(sx - 1, z.y + 1.6))
            }
        }
    }

    private func drawZzz() {
        let base = P(bounds.midX - 58, tableTop - 20)
        for i in 0..<3 {
            let k = ((t * 0.5) + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let a = sin(k * .pi)
            text(i == 2 ? "Z" : "z", at: P(base.x + CGFloat(k) * 12 + CGFloat(sin(k * 6)) * 2, base.y - CGFloat(k) * 18),
                 size: 6.5 + CGFloat(k) * 4, weight: .bold, color: NSColor.white.withAlphaComponent(0.75 * a))
        }
    }

    private func drawMonitor(bpm: Int) {
        let mx = bounds.midX - 152, my = floorY - 56
        let w: CGFloat = 48, h: CGFloat = 32
        Art.line(Col.steelDark, 2.2, P(mx + w / 2, my + h), P(mx + w / 2, floorY - 3))
        Art.lit(Art.rr(NSRect(x: mx + w / 2 - 9, y: floorY - 3.5, width: 18, height: 3.5), 1.5), Col.steelDark)
        let bezel = Art.rr(NSRect(x: mx - 3, y: my - 3, width: w + 6, height: h + 6), 3.5)
        Art.vFill(bezel, Art.rgb(0.42, 0.45, 0.48), Art.rgb(0.2, 0.22, 0.24))
        let screen = Art.rr(NSRect(x: mx, y: my, width: w, height: h), 1.5)
        Art.vFill(screen, Art.rgb(0.02, 0.06, 0.06), Art.rgb(0.01, 0.03, 0.04))
        Art.glow(P(mx + w / 2, my + h / 2), radius: 40, color: Col.ecg.withAlphaComponent(0.06), squash: 0.6)
        Art.clipped(screen) {
            // ECG
            let yb = my + 13
            let ecg = NSBezierPath()
            let n = Int(w - 14)
            for i in 0...n {
                var ph = (Double(i) - t * 28).truncatingRemainder(dividingBy: 22)
                if ph < 0 { ph += 22 }
                let dy: CGFloat = ph < 1 ? -9 * CGFloat(ph) : ph < 2 ? -9 + 13 * CGFloat(ph - 1) : ph < 3 ? 4 - 4 * CGFloat(ph - 2)
                    : (ph > 7 && ph < 11) ? -2.2 * CGFloat(sin((ph - 7) / 4 * .pi)) : 0
                let pt = P(mx + 2 + CGFloat(i), yb + dy)
                i == 0 ? ecg.move(to: pt) : ecg.line(to: pt)
            }
            ecg.lineJoinStyle = .round
            ecg.lineWidth = 2.4; Col.ecg.withAlphaComponent(0.2).setStroke(); ecg.stroke()
            ecg.lineWidth = 0.9; Col.ecg.setStroke(); ecg.stroke()
            // SpO2 pleth
            let pleth = NSBezierPath()
            for i in 0...n {
                let v = sin((Double(i) - t * 28) / 22 * 2 * .pi)
                let pt = P(mx + 2 + CGFloat(i), my + 25 - CGFloat(max(0, v)) * 3.5)
                i == 0 ? pleth.move(to: pt) : pleth.line(to: pt)
            }
            pleth.lineWidth = 0.8; Art.rgb(0.4, 0.75, 1).setStroke(); pleth.stroke()
        }
        text("\(bpm)", at: P(mx + w - 6, my + 8), size: 7, weight: .bold, color: Col.ecg)
        text("98", at: P(mx + w - 6, my + 24), size: 6, weight: .bold, color: Art.rgb(0.4, 0.75, 1))
        Art.line(NSColor.white.withAlphaComponent(0.1), 1, P(mx + 3, my + h - 1), P(mx + 14, my + 1))
    }

    private func drawIV() {
        let x = bounds.midX - 96
        let top = floorY - 52
        Art.line(Col.steel, 1.3, P(x, top - 2), P(x, floorY - 1.5))
        Art.line(Col.steel, 1.1, P(x - 6, top - 2), P(x + 6, top - 2))
        Art.line(Col.steelDark, 1.4, P(x - 6, floorY - 1), P(x + 6, floorY - 1))
        let bag = Art.roundedPoly([P(x - 5, top), P(x + 5, top), P(x + 5.5, top + 12), P(x + 1.5, top + 15), P(x - 1.5, top + 15), P(x - 5.5, top + 12)], radius: 2)
        Art.hFill(bag, Art.rgb(0.75, 0.9, 1, 0.55), Art.rgb(0.55, 0.75, 0.9, 0.35))
        Art.clipped(bag) {
            Art.vFill(NSBezierPath(rect: NSRect(x: x - 6, y: top + 5, width: 12, height: 11)), Art.rgb(0.7, 0.88, 1, 0.5), Art.rgb(0.55, 0.78, 0.95, 0.7))
        }
        Art.line(NSColor.white.withAlphaComponent(0.4), 0.6, P(x - 3, top + 2), P(x - 3, top + 10))
        let chamber = Art.rr(NSRect(x: x - 1.6, y: top + 15, width: 3.2, height: 6), 1.2)
        chamber.fill(with: NSColor.white.withAlphaComponent(0.25))
        let k = CGFloat(Art.ease((t * 1.1).truncatingRemainder(dividingBy: 1)))
        Art.oval(P(x, top + 16 + 4 * k), 0.8, 1).fill(with: Art.rgb(0.75, 0.9, 1, 0.95))
        let tube = Art.smooth([P(x, top + 21), P(x + 3, tableTop + 4), P(bounds.midX - 62, tableTop + 3), P(bounds.midX - 52, tableTop - 3)])
        tube.lineWidth = 0.7; NSColor.white.withAlphaComponent(0.35).setStroke(); tube.stroke()
    }

    // MARK: Characters

    private func breath(_ x: CGFloat) -> CGFloat { CGFloat(sin(t * 1.7 + Double(x) * 0.05)) * 0.5 }

    private func shoulders(x: CGFloat, lean: CGFloat, sway: CGFloat = 0) -> (NSPoint, NSPoint) {
        let hip = P(x + sway, floorY - 17)
        let s = P(hip.x + 20 * sin(lean), hip.y - 20 * cos(lean) - breath(x))
        return (P(s.x - 4, s.y + 1), P(s.x + 4, s.y + 1))
    }

    func drawDoctorHead(x: CGFloat, cy: CGFloat, cap: NSColor, look: CGFloat = 0) {
        let head = Art.oval(P(x, cy), 5.2, 5.4)
        Art.hFill(head, Col.skin, Art.shade(Col.skin, -0.2))
        let c = NSBezierPath()
        c.appendArc(withCenter: P(x, cy - 0.8), radius: 5.7, startAngle: 180, endAngle: 0, clockwise: false)
        c.close()
        Art.vFill(c, Art.shade(cap, 0.25), Art.shade(cap, -0.15))
        Art.rr(NSRect(x: x - 5.8, y: cy - 1.6, width: 11.6, height: 1.6), 0.8).fill(with: Art.shade(cap, -0.2))
        for (dx, dy) in [(-2.5, -3.5), (1, -4.2), (3, -2.6)] as [(CGFloat, CGFloat)] {
            Art.oval(P(x + dx, cy + dy), 0.5).fill(with: NSColor.white.withAlphaComponent(0.35))
        }
        let m = Art.rr(NSRect(x: x - 4.6, y: cy + 0.6, width: 9.2, height: 4.4), 1.8)
        Art.vFill(m, Col.mask, Art.shade(Col.mask, -0.2))
        Art.line(Art.shade(Col.mask, -0.3), 0.4, P(x - 3.5, cy + 2.5), P(x + 3.5, cy + 2.5))
        let blink = (t * 0.33).truncatingRemainder(dividingBy: 1) < 0.04
        for ex in [x - 2 + look * 0.8, x + 2 + look * 0.8] {
            if blink { Art.line(Art.rgb(0.15, 0.1, 0.08), 0.6, P(ex - 0.7, cy - 0.2), P(ex + 0.7, cy - 0.2)) }
            else { Art.oval(P(ex, cy - 0.2), 0.7, 0.75).fill(with: Art.rgb(0.12, 0.08, 0.06)) }
        }
    }

    func drawDoctorBody(x: CGFloat, legPhase: CGFloat, lean: CGFloat = 0, sway: CGFloat = 0, look: CGFloat = 0,
                        scrub: NSColor = Col.scrub, dark: NSColor = Col.scrubDark) {
        let fy = floorY
        let hip = P(x + sway, fy - 17)
        let br = breath(x)
        Art.groundShadow(x: x, y: fy, width: 18, alpha: 0.45)
        let fa = P(x - 3 + 4 * legPhase, fy - 1.2), fb = P(x + 3 - 4 * legPhase, fy - 1.2)
        Art.limb(hip, fa, l1: 8.5, l2: 8.5, bend: -1, width: 3.6, color: Art.shade(dark, -0.1))
        Art.limb(hip, fb, l1: 8.5, l2: 8.5, bend: -1, width: 3.6, color: dark)
        for f in [fa, fb] {
            Art.vFill(Art.rr(NSRect(x: f.x - 2.2, y: f.y - 1.6, width: 5.4, height: 2.8), 1.2), Art.rgb(0.95, 0.96, 0.98), Art.rgb(0.7, 0.72, 0.76))
        }
        Art.at(hip, rotate: lean) {
            let torso = Art.roundedPoly([P(-5.8, 1), P(-6 - br * 0.3, -18.5 - br), P(-2.5, -21.5 - br), P(2.5, -21.5 - br),
                                         P(6 + br * 0.3, -18.5 - br), P(5.8, 1)], radius: 2.6)
            Art.hFill(torso, Art.shade(scrub, 0.15), Art.shade(scrub, -0.25))
            let v = Art.roundedPoly([P(-2.6, -21.3), P(2.6, -21.3), P(0, -17)], radius: 0.6)
            v.fill(with: Art.shade(dark, -0.15))
            Art.rr(NSRect(x: 1.5, y: -15, width: 3, height: 3.4), 0.8).fill(with: Art.shade(scrub, -0.15))
            Art.line(Art.shade(scrub, 0.35).withAlphaComponent(0.6), 0.6, P(-4.2, -17), P(-4.4, -2))
            Art.rr(NSRect(x: -1.2, y: -23.5 - br, width: 2.4, height: 2.5), 0.8).fill(with: Art.shade(Col.skin, -0.15))
            drawDoctorHead(x: look * 0.7, cy: -27.5 - br + abs(look) * 0.3, cap: dark, look: look)
        }
    }

    func drawArm(from s: NSPoint, to h: NSPoint, color: NSColor = Col.scrub, bend: CGFloat = 1) {
        // never stretch past the arm's length
        var h = h
        let d = hypot(h.x - s.x, h.y - s.y)
        if d > 16.8 { h = lerpP(s, h, 16.8 / d) }
        let elbow = Art.joint(s, h, l1: 8.5, l2: 8.5, bend: bend)
        Art.line(color, 3, s, elbow)
        Art.line(Art.shade(Col.skin, -0.05), 2.3, elbow, lerpP(elbow, h, 0.5))
        Art.line(Col.glove, 2.3, lerpP(elbow, h, 0.5), h)
        Art.oval(h, 1.6).fill(with: Art.shade(Col.glove, 0.1))
    }

    private func drawNurse(passingTool: Bool) {
        let fy = floorY
        let station = nurseX
        let trayY = fy - 27
        let tray = P(station - 16, trayY)
        // Mayo stand with an instrument tray (stays put while the nurse moves)
        Art.line(Col.steelDark, 1.2, P(tray.x + 10, trayY + 1), P(tray.x + 10, fy - 1))
        Art.line(Col.steelDark, 1.4, P(tray.x + 5, fy - 1), P(tray.x + 15, fy - 1))
        let tr = Art.rr(NSRect(x: tray.x - 2, y: trayY - 1, width: 20, height: 2.4), 1)
        Art.vFill(tr, Col.steel, Col.steelDark)
        for (i, len) in [(0, 5.0), (1, 4.0), (2, 6.0), (3, 4.5)] as [(Int, CGFloat)] {
            let ix = tray.x + 1 + CGFloat(i) * 4.4
            Art.line(Art.rgb(0.85, 0.88, 0.92), 0.8, P(ix, trayY - 1.8), P(ix + len * 0.6, trayY - 1.6))
        }

        // During surgery: pick up the next instrument, walk over, hand it to the surgeon, walk back.
        let u = opPhase
        let walk = passingTool ? CGFloat(Art.keys(u, [(0, [0]), (0.28, [0]), (0.44, [1]), (0.62, [1]), (0.78, [0])])[0]) : 0
        let reach = passingTool ? CGFloat(Art.keys(u, [(0, [0]), (0.42, [0]), (0.48, [1]), (0.57, [1]), (0.63, [0])])[0]) : 0
        let walking = passingTool && ((u > 0.28 && u < 0.44) || (u > 0.62 && u < 0.78))
        let carrying = passingTool && u > 0.24 && u < 0.53
        let x = station + (docX + 32 - station) * walk
        let leg = walking ? CGFloat(sin(t * 10)) * 0.7 : 0
        let lean = -0.1 * reach + (walking ? -0.04 : 0.02 * CGFloat(sin(t * 0.5)))
        let look: CGFloat = walk > 0.05 ? -1 : CGFloat(Art.keys(t / 9, [(0, [-0.6]), (0.3, [-0.6]), (0.4, [0.8]), (0.6, [0.8]), (0.7, [-0.6])])[0])
        let sway = walking ? 0 : CGFloat(sin(t * 0.7 + 1)) * 1.3
        drawDoctorBody(x: x, legPhase: leg, lean: lean, sway: sway, look: look, scrub: Col.nurse, dark: Col.nurseDark)
        let sh = shoulders(x: x, lean: lean, sway: sway)

        // left hand: holds the instrument up, then offers it in an easy arc
        let hold = P(x - 8, fy - 31)
        let give = P(zone.x + 17 + 6, zone.y - 9)
        let lh: NSPoint
        if walk < 0.02 && !carrying { lh = P(tray.x + 6, trayY - 1) }
        else { lh = P(hold.x + (give.x - hold.x) * reach, hold.y + (give.y - hold.y) * reach - 4 * sin(.pi * reach)) }
        drawArm(from: sh.0, to: lh, color: Col.nurse, bend: 1)
        if carrying { Art.line(Col.steel, 1.2, lh, P(lh.x - 4.5, lh.y + 1)) }

        // right hand: tidies the tray at the station, swings while walking
        let rh: NSPoint
        if walk < 0.05 {
            let tidy = Art.keys(t / 4.5, [(0, [14, -1]), (0.3, [14, -1]), (0.45, [8, -4]), (0.6, [9, -1]), (0.8, [14, -1])])
            rh = P(tray.x + CGFloat(tidy[0]), trayY + CGFloat(tidy[1]))
        } else {
            rh = P(x + 6 - 3 * leg, fy - 21)
        }
        drawArm(from: sh.1, to: rh, color: Col.nurse, bend: 1)
    }

    // MARK: Break: coffee

    func drawCoffeeBreak() {
        let cx = coffeeX, fy = floorY
        // coffee machine
        Art.groundShadow(x: cx, y: fy, width: 30, alpha: 0.45)
        let body = Art.rr(NSRect(x: cx - 13, y: fy - 40, width: 26, height: 40), 3.5)
        Art.lit(body, Art.rgb(0.28, 0.29, 0.32), light: 0.2, dark: 0.35)
        Art.gloss(body, strength: 0.1)
        let panel = Art.rr(NSRect(x: cx - 9, y: fy - 36, width: 18, height: 7), 1.5)
        Art.vFill(panel, Art.rgb(0.55, 0.36, 0.22), Art.rgb(0.35, 0.2, 0.12))
        text("COFFEE", at: P(cx, fy - 32.6), size: 4.6, weight: .black, color: Art.rgb(1, 0.92, 0.8))
        let bay = Art.rr(NSRect(x: cx - 8, y: fy - 25, width: 16, height: 17), 2)
        Art.vFill(bay, Art.rgb(0.08, 0.08, 0.1), Art.rgb(0.16, 0.16, 0.18))
        Art.rr(NSRect(x: cx - 3, y: fy - 25, width: 6, height: 2.5), 0.8).fill(with: Art.rgb(0.45, 0.46, 0.5))
        Art.rr(NSRect(x: cx - 7, y: fy - 9, width: 14, height: 1.6), 0.6).fill(with: Art.rgb(0.4, 0.41, 0.45))
        let led = 0.5 + 0.5 * sin(t * 3)
        Art.glow(P(cx + 7, fy - 27), radius: 4, color: Art.rgb(0.3, 1, 0.4, 0.4 * led))
        Art.oval(P(cx + 7, fy - 27), 0.9).fill(with: Art.mix(Art.rgb(0.1, 0.4, 0.15), Art.rgb(0.4, 1, 0.5), led))

        // doctor walks to the machine, drinks, walks back
        let p = progress
        let stand = cx - 22
        var x = stand
        var facingLeft = false
        var moving = false
        if p < 0.12 { x = docX + (stand - docX) * smooth01(p / 0.12); moving = p > 0.001 }
        else if p >= 0.88 { x = stand + (docX - stand) * smooth01((p - 0.88) / 0.12); facingLeft = true; moving = p < 0.999 }

        Art.at(P(x, 0), mirror: facingLeft) {
            let leg = moving ? CGFloat(sin(t * 9)) : 0
            drawDoctorBody(x: 0, legPhase: leg * 0.7, lean: moving ? 0.04 : 0)
            let sh = shoulders(x: 0, lean: 0)
            drawArm(from: sh.0, to: P(-4 - 3 * leg, fy - 21), bend: 1)
            let cupHand: NSPoint
            if isDrinking { cupHand = P(cupPosition.x - x, cupPosition.y) }
            else if p >= 0.88 { cupHand = P(7, fy - 29) }
            else { cupHand = P(4 + 3 * leg, fy - 21) }
            drawArm(from: sh.1, to: cupHand, bend: 1)
            if isDrinking || p >= 0.88 {
                let cup = Art.roundedPoly([P(cupHand.x - 1.5, cupHand.y - 6), P(cupHand.x + 3.5, cupHand.y - 6),
                                           P(cupHand.x + 3, cupHand.y + 0.5), P(cupHand.x - 1, cupHand.y + 0.5)], radius: 0.8)
                Art.hFill(cup, .white, Art.rgb(0.8, 0.82, 0.86))
                Art.rr(NSRect(x: cupHand.x - 1.3, y: cupHand.y - 3.8, width: 4.6, height: 1.4), 0.4).fill(with: Art.rgb(0.6, 0.38, 0.2))
            }
        }
    }

    // MARK: Collapsed view: a tiny patient monitor

    func drawMiniMonitor(in r: NSRect) {
        let w: CGFloat = 40, h: CGFloat = 20
        let box = NSRect(x: r.midX - w / 2, y: r.midY - h / 2 + 1, width: w, height: h)
        let bezel = Art.rr(box.insetBy(dx: -1.5, dy: -1.5), 4)
        Art.vFill(bezel, Art.rgb(0.42, 0.45, 0.48), Art.rgb(0.2, 0.22, 0.24))
        let screen = Art.rr(box, 2.5)
        Art.vFill(screen, Art.rgb(0.02, 0.07, 0.06), Art.rgb(0.01, 0.03, 0.04))
        Art.clipped(screen) {
            Art.glow(P(box.midX, box.midY), radius: 26, color: Col.ecg.withAlphaComponent(0.10), squash: 0.6)
            // the trace sweeps left to right and fades behind the write head, like a real monitor
            let n = Int(w - 2)
            let period = 19.0
            let head = (t * 22).truncatingRemainder(dividingBy: Double(n))
            let yb = box.midY + 2
            for i in 0..<n {
                var ph = Double(i).truncatingRemainder(dividingBy: period) - 4
                if ph < 0 { ph += period }
                func y(_ ph: Double) -> CGFloat {
                    ph < 1 ? -7 * CGFloat(ph) : ph < 2 ? -7 + 11 * CGFloat(ph - 1) : ph < 3 ? 4 - 4 * CGFloat(ph - 2)
                        : (ph > 6 && ph < 10) ? -2 * CGFloat(sin((ph - 6) / 4 * .pi)) : 0
                }
                var age = head - Double(i)
                if age < 0 { age += Double(n) }
                if age < 2.5 { continue }               // gap at the write head
                let a = max(0.12, 1 - age / Double(n))
                let x0 = box.minX + 1 + CGFloat(i)
                let p0 = P(x0, yb + y(ph)), p1 = P(x0 + 1, yb + y(ph + 1))
                Art.line(Col.ecg.withAlphaComponent(0.25 * a), 2.4, p0, p1)
                Art.line(Col.ecg.withAlphaComponent(a), 1, p0, p1)
            }
            let hx = box.minX + 1 + CGFloat(head)
            Art.glow(P(hx, yb), radius: 4, color: Col.ecg.withAlphaComponent(0.6))
        }
        Art.line(NSColor.white.withAlphaComponent(0.12), 0.8, P(box.minX + 2, box.maxY - 1), P(box.minX + 8, box.minY + 1))
    }

    // MARK: Heart (for the collapsed view)

    func drawHeart(center c: NSPoint, size s: CGFloat, color: NSColor) {
        let p = NSBezierPath()
        p.move(to: P(c.x, c.y + s * 0.38))
        p.curve(to: P(c.x - s / 2, c.y - s * 0.1),
                controlPoint1: P(c.x - s * 0.12, c.y + s * 0.26), controlPoint2: P(c.x - s / 2, c.y + s * 0.12))
        p.curve(to: P(c.x, c.y - s * 0.28),
                controlPoint1: P(c.x - s / 2, c.y - s * 0.48), controlPoint2: P(c.x - s * 0.06, c.y - s * 0.46))
        p.curve(to: P(c.x + s / 2, c.y - s * 0.1),
                controlPoint1: P(c.x + s * 0.06, c.y - s * 0.46), controlPoint2: P(c.x + s / 2, c.y - s * 0.48))
        p.curve(to: P(c.x, c.y + s * 0.38),
                controlPoint1: P(c.x + s / 2, c.y + s * 0.12), controlPoint2: P(c.x + s * 0.12, c.y + s * 0.26))
        Art.glow(c, radius: s * 0.9, color: color.withAlphaComponent(0.25))
        Art.vFill(p, Art.shade(color, 0.25), Art.shade(color, -0.25))
        Art.oval(P(c.x - s * 0.22, c.y - s * 0.16), s * 0.1, s * 0.07).fill(with: NSColor.white.withAlphaComponent(0.5))
    }
}
