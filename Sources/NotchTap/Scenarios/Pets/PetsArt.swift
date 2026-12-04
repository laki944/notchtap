import AppKit

private func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

/// Body proportions and fur colors per species. Local frame: facing +x, ground at y = 0, y grows down.
private struct Look {
    let fur: NSColor, belly: NSColor, dark: NSColor, accent: NSColor
    let rx: CGFloat, ry: CGFloat, head: CGFloat, leg: CGFloat
    static func of(_ k: PetsScenario.Kind) -> Look {
        switch k {
        case .dog: return Look(fur: Art.rgb(0.88, 0.64, 0.36), belly: Art.rgb(0.99, 0.90, 0.74), dark: Art.rgb(0.58, 0.36, 0.18),
                               accent: Art.rgb(0.85, 0.2, 0.25), rx: 12, ry: 7.2, head: 6, leg: 8)
        case .cat: return Look(fur: Art.rgb(0.62, 0.63, 0.68), belly: Art.rgb(0.93, 0.93, 0.95), dark: Art.rgb(0.34, 0.35, 0.40),
                               accent: Art.rgb(0.25, 0.6, 0.9), rx: 11, ry: 6, head: 5.4, leg: 7.5)
        case .bunny: return Look(fur: Art.rgb(0.90, 0.82, 0.72), belly: Art.rgb(1, 0.98, 0.95), dark: Art.rgb(0.62, 0.50, 0.40),
                                 accent: Art.rgb(1, 0.6, 0.7), rx: 8.5, ry: 7, head: 5, leg: 4.5)
        }
    }
}

enum PetPose { case sleep, stand, run, jump }

extension PetsScenario {
    // MARK: Layout

    var floorY: CGFloat { bounds.height - 22 }
    var bedX: CGFloat { bounds.midX + 20 }

    // MARK: The animals

    /// Draws a pet standing on `foot`. `gait` drives the legs, `wag` the tail (−1…1), `hop` lifts it off the ground.
    func drawPet(_ kind: Kind, at foot: NSPoint, scale s: CGFloat, facingLeft: Bool = false, pose: PetPose,
                 gait: CGFloat = 0, wag: CGFloat = 0, hop: CGFloat = 0, eyesOpen: Bool = true, tongue: Bool = false,
                 nibble: CGFloat = 0, seed: Double = 0) {
        let L = Look.of(kind)
        if pose != .jump || hop < 4 { Art.groundShadow(x: foot.x, y: foot.y, width: (L.rx * 2.2 - hop * 0.4) * s, alpha: 0.35) }
        Art.at(P(foot.x, foot.y - hop * s), scale: s, mirror: facingLeft) {
            if pose == .sleep { drawSleeping(kind, L, seed: seed) } else { drawStanding(kind, L, pose: pose, gait: gait, wag: wag,
                                                                                         eyesOpen: eyesOpen, tongue: tongue, nibble: nibble) }
        }
    }

    private func drawStanding(_ kind: Kind, _ L: Look, pose: PetPose, gait: CGFloat, wag: CGFloat, eyesOpen: Bool, tongue: Bool, nibble: CGFloat) {
        let bunny = kind == .bunny
        let moving = pose == .run
        let bob = moving ? abs(sin(gait)) * 1.4 : CGFloat(sin(t * 1.8)) * 0.25
        let bodyY = (bunny ? -(L.ry + L.leg * 0.4) : -(L.leg + L.ry * 0.55)) - bob
        let stride: CGFloat = moving ? L.rx * 0.32 : 0
        let hipF = P(L.rx * 0.55, bodyY + L.ry * 0.3), hipB = P(-L.rx * 0.55, bodyY + L.ry * 0.3)

        func legs(far: Bool) {
            let c = far ? Art.shade(L.dark, -0.1) : L.fur
            let off: CGFloat = far ? .pi * 0.55 : 0
            for front in [true, false] {
                let ph = gait + (front ? 0 : .pi) + off
                var footX = (front ? hipF.x : hipB.x) + sin(ph) * stride
                var footY = moving ? -max(0, cos(ph)) * 2.2 : 0
                if pose == .jump { footX += front ? L.rx * 0.35 : -L.rx * 0.4; footY = -L.leg * 0.35 }
                if bunny && !front {          // big hind feet
                    Art.oval(P(footX - 1, footY - 1.4), L.leg * 0.75, 1.6).fill(with: c)
                    Art.oval(P(hipB.x - 1, bodyY + L.ry * 0.25), L.ry * 0.65).fill(with: c)
                    continue
                }
                let hip = front ? hipF : hipB
                Art.limb(P(hip.x + (far ? 1.2 : 0), hip.y), P(footX + (far ? 1.2 : 0), footY), l1: (footY - hip.y) * 0.55 + 1,
                         l2: (footY - hip.y) * 0.55 + 1, bend: front ? -1 : 1, width: bunny ? 2.4 : 2.8, color: c)
                Art.oval(P(footX + (far ? 1.2 : 0) + 0.6, footY - 0.8), 1.7, 1.1).fill(with: Art.shade(c, -0.05))
            }
        }

        legs(far: true)
        drawTail(kind, L, base: P(-L.rx * 0.9, bodyY - L.ry * 0.25), wag: wag, sleeping: false)
        // body
        let body = Art.oval(P(0, bodyY), L.rx, L.ry)
        Art.vFill(body, Art.shade(L.fur, 0.1), Art.shade(L.fur, -0.12))
        Art.clipped(body) {
            Art.oval(P(L.rx * 0.15, bodyY + L.ry * 0.85), L.rx * 0.8, L.ry * 0.6).fill(with: L.belly)
            if kind == .cat {
                for i in 0..<4 {
                    let x = -L.rx * 0.6 + CGFloat(i) * L.rx * 0.38
                    Art.line(Art.shade(L.dark, 0).withAlphaComponent(0.55), 1.4, P(x, bodyY - L.ry), P(x - 1.5, bodyY - L.ry * 0.1))
                }
            }
            if kind == .dog { Art.glow(P(-L.rx * 0.35, bodyY - L.ry * 0.3), radius: L.ry * 0.7, color: L.dark.withAlphaComponent(0.35)) }
            Art.glow(P(-L.rx * 0.2, bodyY - L.ry * 0.7), radius: L.rx * 0.8, color: NSColor.white.withAlphaComponent(0.12), squash: 0.5)
        }
        legs(far: false)
        // collar
        if kind != .bunny {
            Art.line(L.accent, 1.6, P(L.rx * 0.62, bodyY - L.ry * 0.85), P(L.rx * 0.82, bodyY - L.ry * 0.1))
            Art.oval(P(L.rx * 0.8, bodyY + 0.6), 1.1).fill(with: Art.rgb(1, 0.85, 0.3))
        }
        let nod = nibble > 0 ? CGFloat(sin(t * 9)) * 0.6 * nibble + nibble * 2.5 : 0
        drawHead(kind, L, center: P(L.rx * 0.95, bodyY - L.ry * 0.85 + nod), eyesOpen: eyesOpen, tongue: tongue, sleeping: false)
    }

    private func drawSleeping(_ kind: Kind, _ L: Look, seed: Double) {
        let breath = 1 + 0.045 * CGFloat(sin(t * 1.6 + seed))
        let bodyC = P(0, -L.ry * 0.85 * breath)
        if kind == .bunny {
            let b = Art.oval(bodyC, L.rx * 1.05, L.ry * 0.9 * breath)
            Art.vFill(b, Art.shade(L.fur, 0.1), Art.shade(L.fur, -0.12))
            Art.glow(P(-L.rx * 0.9, bodyC.y - 1), radius: 3.2, color: NSColor.white.withAlphaComponent(0.9), core: 0.6)
            drawHead(kind, L, center: P(L.rx * 0.75, -L.head * 0.9), eyesOpen: false, tongue: false, sleeping: true)
            return
        }
        let bc = P(-1, -L.ry * 1.0 * breath)
        let b = Art.oval(bc, L.rx * 0.92, L.ry * 1.0 * breath)
        Art.vFill(b, Art.shade(L.fur, 0.12), Art.shade(L.fur, -0.15))
        Art.clipped(b) {
            // curled hind leg
            let haunch = Art.oval(P(-L.rx * 0.32, -L.ry * 0.62), L.ry * 0.78, L.ry * 0.7)
            Art.vFill(haunch, Art.shade(L.fur, 0.02), Art.shade(L.fur, -0.2))
            haunch.lineWidth = 0.6; Art.shade(L.fur, -0.3).withAlphaComponent(0.5).setStroke(); haunch.stroke()
            if kind == .cat {
                for i in 0..<4 {
                    let x = -L.rx * 0.65 + CGFloat(i) * L.rx * 0.4
                    Art.line(L.dark.withAlphaComponent(0.5), 1.4, P(x, bc.y - L.ry), P(x - 1.5, bc.y))
                }
            }
            if kind == .dog { Art.glow(P(-L.rx * 0.1, bc.y - L.ry * 0.6), radius: L.ry * 0.8, color: L.dark.withAlphaComponent(0.3)) }
            Art.glow(P(-L.rx * 0.1, bc.y - L.ry * 0.7), radius: L.rx * 0.7, color: NSColor.white.withAlphaComponent(0.16), squash: 0.5)
        }
        // tail wrapped around the front, with a lazy twitch at the tip
        drawTail(kind, L, base: P(-L.rx * 0.85, -L.ry * 0.45), wag: CGFloat(sin(t * 0.7 + seed)) * 0.3, sleeping: true)
        // front paws and the head resting on them
        Art.oval(P(L.rx * 0.7, -1.3), 2.4, 1.4).fill(with: Art.shade(L.fur, -0.05))
        Art.oval(P(L.rx * 1.0, -1.1), 2.4, 1.4).fill(with: L.fur)
        drawHead(kind, L, center: P(L.rx * 0.62, -L.head * 0.95), eyesOpen: false, tongue: false, sleeping: true)
    }

    private func drawTail(_ kind: Kind, _ L: Look, base: NSPoint, wag: CGFloat, sleeping: Bool) {
        switch kind {
        case .bunny:
            Art.glow(P(base.x - 1, base.y), radius: 3.6, color: NSColor.white.withAlphaComponent(0.9), core: 0.55)
        case .dog:
            let pts: [NSPoint]
            if sleeping {
                pts = [base, P(-L.rx * 0.75, -1.0), P(-L.rx * 0.1, -0.9), P(L.rx * 0.25, -2.6 - wag)]
            } else {
                let a = -2.0 + wag * 0.55
                pts = [base, P(base.x + 4.5 * cos(a), base.y + 4.5 * sin(a)), P(base.x + 9 * cos(a + 0.35), base.y + 9 * sin(a + 0.35))]
            }
            let tail = Art.smooth(pts); tail.lineWidth = sleeping ? 2.4 : 3; tail.lineCapStyle = .round
            Art.shade(L.fur, sleeping ? -0.12 : 0).setStroke(); tail.stroke()
            tail.lineWidth = 1; Art.shade(L.fur, 0.25).setStroke(); tail.stroke()
        case .cat:
            let pts: [NSPoint]
            if sleeping {
                pts = [base, P(-L.rx * 0.8, -1.0), P(0, -0.9), P(L.rx * 0.45, -2.4 - wag * 2)]
            } else {
                let sw = CGFloat(sin(t * 1.3)) * 2 + wag * 2
                pts = [base, P(base.x - 5, base.y - 1), P(base.x - 8 + sw * 0.3, base.y - 7), P(base.x - 6 + sw, base.y - 12)]
            }
            let tail = Art.smooth(pts); tail.lineWidth = 2.6; tail.lineCapStyle = .round
            L.fur.setStroke(); tail.stroke()
            let tip = pts.last!
            Art.oval(tip, 1.3).fill(with: L.dark)
        }
    }

    private func drawHead(_ kind: Kind, _ L: Look, center hc: NSPoint, eyesOpen: Bool, tongue: Bool, sleeping: Bool) {
        let r = L.head
        // ears behind the head
        switch kind {
        case .cat:
            for (dx, shade) in [(-0.55, -0.15), (0.2, 0.0)] as [(CGFloat, Double)] {
                let ear = Art.roundedPoly([P(hc.x + (dx - 0.2) * r, hc.y - r * 0.55), P(hc.x + (dx + 0.05) * r, hc.y - r * 1.45),
                                           P(hc.x + (dx + 0.45) * r, hc.y - r * 0.7)], radius: 0.8)
                ear.fill(with: Art.shade(L.fur, shade))
                Art.roundedPoly([P(hc.x + (dx - 0.05) * r, hc.y - r * 0.7), P(hc.x + (dx + 0.06) * r, hc.y - r * 1.2),
                                 P(hc.x + (dx + 0.3) * r, hc.y - r * 0.78)], radius: 0.4).fill(with: Art.rgb(1, 0.7, 0.75, 0.8))
            }
        case .bunny:
            for (dx, shade) in [(-0.45, -0.12), (0.05, 0.0)] as [(CGFloat, Double)] {
                let a: CGFloat = sleeping ? -1.35 : -0.2 + dx * 0.4 + CGFloat(sin(t * 0.9 + Double(dx) * 3)) * 0.06
                Art.at(P(hc.x + dx * r, hc.y - r * 0.6), rotate: a) {
                    Art.oval(P(0, -r * 1.05), r * 0.36, r * 1.15).fill(with: Art.shade(L.fur, shade))
                    Art.oval(P(0.2, -r * 1.0), r * 0.18, r * 0.85).fill(with: Art.rgb(1, 0.72, 0.78, 0.85))
                }
            }
        case .dog: break
        }
        // head
        let head = Art.oval(hc, r * (kind == .dog ? 1.05 : 1), r)
        Art.vFill(head, Art.shade(L.fur, 0.12), Art.shade(L.fur, -0.1))
        // snout
        let snoutC = P(hc.x + r * (kind == .dog ? 0.85 : 0.6), hc.y + r * 0.3)
        let snout = Art.oval(snoutC, r * (kind == .dog ? 0.62 : 0.4), r * (kind == .dog ? 0.42 : 0.32))
        snout.fill(with: L.belly)
        let noseC = P(snoutC.x + r * (kind == .dog ? 0.5 : 0.3), snoutC.y - r * 0.12)
        Art.oval(noseC, kind == .dog ? 1.3 : 0.8, kind == .dog ? 1.0 : 0.6).fill(with: kind == .dog ? Art.rgb(0.15, 0.1, 0.08) : Art.rgb(1, 0.55, 0.62))
        if tongue && kind == .dog {
            let pant = 1 + 0.25 * CGFloat(sin(t * 12))
            Art.oval(P(snoutC.x + r * 0.15, snoutC.y + r * 0.45 * pant), 1.1, 1.6 * pant).fill(with: Art.rgb(0.95, 0.42, 0.5))
        }
        if kind == .cat {
            for dy in [-0.4, 0.4] as [CGFloat] {
                Art.line(NSColor.white.withAlphaComponent(0.6), 0.35, P(snoutC.x + 0.5, snoutC.y), P(snoutC.x + r * 0.9, snoutC.y + dy * 1.6))
            }
        }
        // eye
        let eye = P(hc.x + r * 0.3, hc.y - r * 0.18)
        let blink = (t * 0.25 + Double(L.rx)).truncatingRemainder(dividingBy: 1) < 0.03
        if eyesOpen && !blink {
            Art.oval(eye, 1.05, 1.2).fill(with: Art.rgb(0.1, 0.07, 0.05))
            Art.oval(P(eye.x + 0.35, eye.y - 0.4), 0.38).fill(with: .white)
        } else {
            let lid = NSBezierPath()
            lid.appendArc(withCenter: P(eye.x, eye.y - 0.5), radius: 1.2, startAngle: 20, endAngle: 160)
            lid.lineWidth = 0.6; Art.rgb(0.15, 0.1, 0.08).setStroke(); lid.stroke()
        }
        // dog's floppy ear in front
        if kind == .dog {
            let swing = sleeping ? 0.4 : CGFloat(sin(t * 3)) * 0.15
            let ear = Art.smooth([P(hc.x - r * 0.15, hc.y - r * 0.85), P(hc.x - r * 0.85, hc.y - r * 0.35),
                                  P(hc.x - r * (0.75 + swing), hc.y + r * 0.75), P(hc.x - r * 0.1, hc.y + r * 0.1)], closed: true)
            Art.vFill(ear, L.dark, Art.shade(L.dark, -0.2))
        }
        // blush
        Art.oval(P(hc.x + r * 0.15, hc.y + r * 0.35), r * 0.25, r * 0.14).fill(with: Art.rgb(1, 0.5, 0.55, 0.3))
    }

    // MARK: Focus: the nap room

    /// Sky outside the window from afternoon to night, following session progress.
    private func skyColors(_ p: Double) -> (NSColor, NSColor) {
        let k = Art.keys(min(0.999, p), [(0, [0.45, 0.70, 0.95, 0.78, 0.90, 1]), (0.35, [0.50, 0.50, 0.80, 1, 0.70, 0.45]),
                                          (0.65, [0.18, 0.15, 0.36, 0.60, 0.35, 0.50]), (0.9, [0.03, 0.04, 0.12, 0.10, 0.12, 0.26]),
                                          (0.999, [0.03, 0.04, 0.12, 0.10, 0.12, 0.26])])
        return (Art.rgb(k[0], k[1], k[2]), Art.rgb(k[3], k[4], k[5]))
    }

    func drawNapRoom() { drawRoom(night: progress, napping: true) }

    private func drawRoom(night p: Double, napping: Bool) {
        let w = bounds.width, fy = floorY, top = dropTop - 1
        // wallpaper
        let wall = NSBezierPath(rect: NSRect(x: 0, y: top, width: w, height: fy - top))
        Art.vFill(wall, Art.rgb(0.26, 0.20, 0.26), Art.rgb(0.36, 0.27, 0.30))
        Art.clipped(wall) {
            var x: CGFloat = 8
            var row = 0
            while x < w {
                var y = top + 10 + CGFloat(row % 2) * 9
                while y < fy - 12 { Art.oval(P(x, y), 1.1).fill(with: NSColor.white.withAlphaComponent(0.05)); y += 18 }
                x += 12; row += 1
            }
        }
        Art.vFill(NSBezierPath(rect: NSRect(x: 0, y: fy - 7, width: w, height: 7)), Art.rgb(0.85, 0.80, 0.74), Art.rgb(0.62, 0.56, 0.50))

        // window with the sky outside
        let win = NSRect(x: 150, y: dropTop + 14, width: 92, height: 50)
        let (st, sb) = skyColors(p)
        Art.vFill(NSBezierPath(rect: win), st, sb)
        Art.clipped(NSBezierPath(rect: win)) {
            let sunY = win.minY + 12 + CGFloat(min(1, p / 0.5)) * 50
            if p < 0.55 {
                Art.glow(P(win.minX + 62, sunY), radius: 24, color: Art.rgb(1, 0.85, 0.5, 0.6))
                Art.oval(P(win.minX + 62, sunY), 6).fill(with: Art.rgb(1, 0.92, 0.65))
            }
            if p > 0.55 {
                let a = min(1, (p - 0.55) / 0.2)
                for i in 0..<14 {
                    Art.oval(P(win.minX + hash01(i * 2 + 500) * win.width, win.minY + hash01(i * 2 + 501) * win.height * 0.8),
                             0.6).fill(with: NSColor.white.withAlphaComponent(a * (0.5 + 0.5 * sin(t * 2 + Double(i)))))
                }
                let moon = P(win.minX + 22, win.minY + 14)
                Art.glow(moon, radius: 12, color: Art.rgb(0.9, 0.95, 1, 0.35 * a))
                Art.oval(moon, 4.5).fill(with: Art.rgb(1, 0.98, 0.88, a))
                Art.oval(P(moon.x + 2, moon.y - 1), 4).fill(with: st.withAlphaComponent(a))
            }
            // rooftops across the street
            for i in 0..<5 {
                let x = win.minX + CGFloat(i) * 22 - 4, hh = 10 + hash01(i + 520) * 8
                Art.rr(NSRect(x: x, y: win.maxY - hh, width: 18, height: hh + 2), 1).fill(with: Art.rgb(0.12, 0.10, 0.16, 0.9))
                if p > 0.5 && hash01(i + 530) > 0.3 {
                    Art.rr(NSRect(x: x + 6, y: win.maxY - hh + 3, width: 3, height: 3), 0.5).fill(with: Art.rgb(1, 0.85, 0.45, min(1, (p - 0.5) * 4)))
                }
            }
        }
        let frame = NSBezierPath(rect: win); frame.lineWidth = 3
        Art.rgb(0.92, 0.88, 0.82).setStroke(); frame.stroke()
        Art.line(Art.rgb(0.92, 0.88, 0.82), 2, P(win.midX, win.minY), P(win.midX, win.maxY))
        Art.line(Art.rgb(0.92, 0.88, 0.82), 2, P(win.minX, win.midY), P(win.maxX, win.midY))
        Art.rr(NSRect(x: win.minX - 6, y: win.maxY + 1, width: win.width + 12, height: 4), 1.5).fill(with: Art.rgb(0.86, 0.82, 0.76))
        // curtains
        for (x0, dir) in [(win.minX - 10, 1.0), (win.maxX + 10, -1.0)] as [(CGFloat, CGFloat)] {
            let sway = CGFloat(sin(t * 0.6)) * 0.8
            let c = Art.smooth([P(x0, win.minY - 6), P(x0 + dir * 14, win.minY - 6), P(x0 + dir * (9 + sway), win.midY),
                                P(x0 + dir * 12, win.maxY + 10), P(x0, win.maxY + 10)], closed: true, tension: 0.7)
            Art.hFill(c, Art.rgb(0.75, 0.32, 0.35), Art.rgb(0.55, 0.2, 0.25))
        }
        Art.line(Art.rgb(0.55, 0.42, 0.3), 1.6, P(win.minX - 14, win.minY - 6), P(win.maxX + 14, win.minY - 6))
        // a plant on the sill
        let pot = Art.roundedPoly([P(win.maxX - 16, win.maxY - 5), P(win.maxX - 7, win.maxY - 5), P(win.maxX - 8, win.maxY + 1), P(win.maxX - 15, win.maxY + 1)], radius: 1)
        Art.vFill(pot, Art.rgb(0.85, 0.48, 0.32), Art.rgb(0.6, 0.3, 0.2))
        for (dx, dy) in [(-4.0, -9.0), (0.0, -11.0), (4.0, -8.0), (-1.0, -6.0)] as [(CGFloat, CGFloat)] {
            Art.oval(P(win.maxX - 11.5 + dx, win.maxY - 5 + dy * 0.8), 2.6, 1.6).fill(with: Art.rgb(0.35, 0.65, 0.4))
        }

        // framed paw picture
        let pic = NSRect(x: bounds.midX + 26, y: dropTop + 16, width: 26, height: 20)
        Art.rr(pic.insetBy(dx: -2, dy: -2), 1.5).fill(with: Art.rgb(0.55, 0.40, 0.26))
        Art.vFill(NSBezierPath(rect: pic), Art.rgb(0.95, 0.88, 0.75), Art.rgb(0.85, 0.75, 0.6))
        drawPaw(at: P(pic.midX, pic.midY + 1), size: 6, color: Art.rgb(0.75, 0.4, 0.35))

        // floor
        let floor = NSBezierPath(rect: NSRect(x: 0, y: fy, width: w, height: bounds.height - fy))
        Art.vFill(floor, Art.rgb(0.55, 0.38, 0.26), Art.rgb(0.40, 0.26, 0.18))
        Art.clipped(floor) {
            var x: CGFloat = -10
            while x < w { Art.line(Art.rgb(0.3, 0.18, 0.12, 0.5), 0.6, P(x, fy), P(x - 14, bounds.height)); x += 34 }
        }
        Art.oval(P(bedX - 10, fy + 9), 110, 10).fill(with: Art.rgb(0.42, 0.55, 0.62, 0.75))
        Art.oval(P(bedX - 10, fy + 9), 96, 7.5).fill(with: Art.rgb(0.52, 0.66, 0.72, 0.6))

        // floor lamp: comes on as it gets dark
        let lampX = bounds.width - 120
        let on = CGFloat(min(1, max(0, (p - 0.4) / 0.15)))
        Art.line(Art.rgb(0.25, 0.22, 0.2), 1.6, P(lampX, fy + 4), P(lampX, dropTop + 46))
        Art.oval(P(lampX, fy + 4), 7, 1.8).fill(with: Art.rgb(0.25, 0.22, 0.2))
        let shade = Art.roundedPoly([P(lampX - 7, dropTop + 30), P(lampX + 7, dropTop + 30), P(lampX + 11, dropTop + 46), P(lampX - 11, dropTop + 46)], radius: 1.5)
        Art.vFill(shade, Art.mix(Art.rgb(0.85, 0.78, 0.65), Art.rgb(1, 0.92, 0.7), Double(on)), Art.mix(Art.rgb(0.7, 0.62, 0.5), Art.rgb(1, 0.8, 0.5), Double(on)))

        // side table with a book stack, and the food bowl
        let tx = bounds.width - 168
        Art.rr(NSRect(x: tx - 14, y: fy - 22, width: 28, height: 3), 1).fill(with: Art.rgb(0.5, 0.33, 0.22))
        Art.line(Art.rgb(0.42, 0.28, 0.18), 2, P(tx - 10, fy - 19), P(tx - 11, fy + 3))
        Art.line(Art.rgb(0.42, 0.28, 0.18), 2, P(tx + 10, fy - 19), P(tx + 11, fy + 3))
        for (i, c) in [Art.rgb(0.3, 0.5, 0.7), Art.rgb(0.8, 0.6, 0.3), Art.rgb(0.6, 0.3, 0.35)].enumerated() {
            Art.rr(NSRect(x: tx - 9 + CGFloat(i), y: fy - 25.5 - CGFloat(i) * 3, width: 16 - CGFloat(i) * 2, height: 3), 0.6).fill(with: c)
        }
        let bowlX = bedX - 50
        let bowl = Art.roundedPoly([P(bowlX - 8, fy - 4), P(bowlX + 8, fy - 4), P(bowlX + 6, fy + 2), P(bowlX - 6, fy + 2)], radius: 1.5)
        Art.vFill(bowl, Look.of(pet.kind).accent, Art.shade(Look.of(pet.kind).accent, -0.3))
        Art.oval(P(bowlX, fy - 4.2), 7, 1.4).fill(with: pet.kind == .bunny ? Art.rgb(0.5, 0.75, 0.35) : Art.rgb(0.55, 0.35, 0.2))

        // the other family members
        for o in others {
            switch o.kind {
            case .cat: drawPet(.cat, at: P(win.minX + 22, win.maxY + 1), scale: 0.95, pose: .sleep, seed: 2)
            case .dog: drawPet(.dog, at: P(bounds.midX - 95, fy + 6), scale: 1.25, pose: .sleep, seed: 4)
            case .bunny:
                if napping { drawPet(.bunny, at: P(bounds.width - 200, fy + 4), scale: 1.2, pose: .sleep, seed: 6) }
            }
        }

        // the pet on duty, asleep in its basket
        if napping {
            drawBed(back: true)
            drawPet(pet.kind, at: P(bedX, fy + 1), scale: 1.45, pose: .sleep, seed: 0)
            drawBed(back: false)
            drawZzz(from: P(bedX + 22, fy - 18))
            if p > 0.3 && p < 0.92 { drawDream(at: P(bedX + 48, fy - 44), p: p) }
        }

        // evening light
        let dark = CGFloat(Art.keys(min(0.999, p), [(0, [0]), (0.4, [0.08]), (0.75, [0.32]), (0.999, [0.38])])[0])
        NSBezierPath(rect: NSRect(x: 0, y: top, width: w, height: bounds.height - top)).fill(with: Art.rgb(0.03, 0.02, 0.10, Double(dark)))
        if on > 0 {
            Art.glow(P(lampX, dropTop + 44), radius: 110, color: Art.rgb(1, 0.8, 0.5, 0.22 * Double(on)))
            Art.glow(P(lampX, fy + 4), radius: 60, color: Art.rgb(1, 0.8, 0.5, 0.18 * Double(on)), squash: 0.25)
        }
    }

    private func drawBed(back: Bool) {
        let fy = floorY, x = bedX
        if back {
            let rim = Art.oval(P(x, fy - 3), 30, 9)
            Art.vFill(rim, Art.rgb(0.55, 0.36, 0.55), Art.rgb(0.38, 0.22, 0.38))
            Art.oval(P(x, fy - 2), 25, 6).fill(with: Art.rgb(0.95, 0.85, 0.80))
        } else {
            let front = NSBezierPath()
            front.move(to: P(x - 30, fy - 3))
            front.curve(to: P(x + 30, fy - 3), controlPoint1: P(x - 26, fy + 9), controlPoint2: P(x + 26, fy + 9))
            front.line(to: P(x + 30, fy + 1))
            front.curve(to: P(x - 30, fy + 1), controlPoint1: P(x + 26, fy + 11), controlPoint2: P(x - 26, fy + 11))
            front.close()
            Art.vFill(front, Art.rgb(0.62, 0.42, 0.62), Art.rgb(0.42, 0.25, 0.42))
            Art.groundShadow(x: x, y: fy + 6, width: 64, alpha: 0.3)
        }
    }

    private func drawZzz(from base: NSPoint) {
        for i in 0..<3 {
            let k = ((t * 0.45) + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            text(i == 2 ? "Z" : "z", at: P(base.x + CGFloat(k) * 14 + CGFloat(sin(k * 6)) * 2, base.y - CGFloat(k) * 20),
                 size: 6 + CGFloat(k) * 4, weight: .bold, color: NSColor.white.withAlphaComponent(0.8 * sin(k * .pi)))
        }
    }

    /// Dream bubble: what the pet dreams of.
    private func drawDream(at c: NSPoint, p: Double) {
        let a = min(1, min((p - 0.3) / 0.06, (0.92 - p) / 0.06))
        withAlpha(a) {
            Art.oval(P(c.x - 18, c.y + 18), 1.6).fill(with: NSColor.white.withAlphaComponent(0.7))
            Art.oval(P(c.x - 12, c.y + 11), 2.6).fill(with: NSColor.white.withAlphaComponent(0.75))
            let bob = CGFloat(sin(t * 1.5)) * 1.2
            let cloud = Art.smooth([P(c.x - 14, c.y + bob), P(c.x - 8, c.y - 9 + bob), P(c.x + 4, c.y - 11 + bob),
                                    P(c.x + 14, c.y - 4 + bob), P(c.x + 10, c.y + 7 + bob), P(c.x - 6, c.y + 8 + bob)], closed: true)
            cloud.fill(with: NSColor.white.withAlphaComponent(0.85))
            let q = P(c.x, c.y - 1 + bob)
            switch pet.kind {
            case .dog:   // a bone
                Art.line(Art.rgb(0.85, 0.8, 0.7), 2.2, P(q.x - 5, q.y), P(q.x + 5, q.y))
                for dx in [-5.5, 5.5] as [CGFloat] { for dy in [-1.4, 1.4] as [CGFloat] { Art.oval(P(q.x + dx, q.y + dy), 1.6).fill(with: Art.rgb(0.85, 0.8, 0.7)) } }
            case .cat:   // a fish
                let fish = Art.oval(P(q.x - 1, q.y), 5, 2.8)
                Art.vFill(fish, Art.rgb(0.5, 0.75, 0.95), Art.rgb(0.3, 0.5, 0.8))
                Art.roundedPoly([P(q.x + 3.5, q.y), P(q.x + 7, q.y - 3), P(q.x + 7, q.y + 3)], radius: 0.5).fill(with: Art.rgb(0.3, 0.5, 0.8))
                Art.oval(P(q.x - 3.5, q.y - 0.6), 0.6).fill(with: .black)
            case .bunny: // a carrot
                Art.roundedPoly([P(q.x - 6, q.y - 1.5), P(q.x + 4, q.y - 0.5), P(q.x + 4, q.y + 0.8), P(q.x - 6, q.y + 2)], radius: 1)
                    .fill(with: Art.rgb(1, 0.55, 0.15))
                Art.line(Art.rgb(0.3, 0.7, 0.3), 1.2, P(q.x + 4, q.y), P(q.x + 7, q.y - 2.5))
                Art.line(Art.rgb(0.3, 0.7, 0.3), 1.2, P(q.x + 4, q.y), P(q.x + 7.5, q.y + 1))
            }
        }
    }

    // MARK: Done: playtime in the room

    func drawPlaytime() {
        drawRoom(night: 1, napping: false)
        let fy = floorY
        drawBed(back: true); drawBed(back: false)
        // happy hops in front of the basket, tail going wild
        let k = (t * 1.4).truncatingRemainder(dividingBy: 1)
        let hop = CGFloat(sin(k * .pi)) * 9
        let turn = Int(t / 2.2) % 2 == 1
        drawPet(pet.kind, at: P(bedX - 6, fy + 8), scale: 1.5, facingLeft: turn, pose: hop > 1 ? .jump : .stand,
                wag: CGFloat(sin(t * 18)), hop: hop, eyesOpen: true, tongue: true)
        for i in 0..<3 {
            let q = (t * 0.6 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            drawPawHeart(center: P(bedX - 6 + CGFloat(sin(q * 5 + Double(i))) * 10 + CGFloat(i - 1) * 10, fy - 30 - CGFloat(q) * 30),
                         size: 7 + CGFloat(q) * 3, color: Art.rgb(1, 0.4, 0.55, sin(q * .pi)))
        }
        // the rest of the family is up too
        for o in others where o.kind != .cat {
            let x = o.kind == .dog ? bounds.midX - 95 : bounds.width - 205
            drawPet(o.kind, at: P(x, fy + 6), scale: 1.25, facingLeft: false, pose: .stand, wag: CGFloat(sin(t * 10)), eyesOpen: true,
                    tongue: o.kind == .dog)
        }
    }

    // MARK: Break: the yard

    private var yardGround: CGFloat { bounds.height - 18 }

    func drawYard() {
        let w = bounds.width, gy = yardGround, top = dropTop - 1
        Art.vFill(NSBezierPath(rect: NSRect(x: 0, y: top, width: w, height: gy - top)), Art.rgb(0.20, 0.38, 0.66), Art.rgb(0.62, 0.74, 0.88))
        Art.glow(P(60, dropTop + 26), radius: 60, color: Art.rgb(1, 0.92, 0.65, 0.55))
        Art.oval(P(60, dropTop + 26), 9).fill(with: Art.rgb(1, 0.96, 0.78))
        for i in 0..<4 {
            let x = (hash01(i + 600) * w + CGFloat(t) * 3 * (0.6 + hash01(i + 601))).truncatingRemainder(dividingBy: w + 80) - 40
            let y = dropTop + 18 + hash01(i + 602) * 24
            for j in 0..<4 { Art.oval(P(x + CGFloat(j) * 7 - 10, y - (j == 1 || j == 2 ? 3 : 0)), 7, 5).fill(with: NSColor.white.withAlphaComponent(0.55)) }
        }
        // distant trees and hedge
        for i in 0..<9 {
            let x = CGFloat(i) * 70 + hash01(i + 610) * 30, r = 18 + hash01(i + 611) * 10
            Art.oval(P(x, gy - 30), r, r * 0.9).fill(with: Art.rgb(0.35, 0.58, 0.38))
            Art.oval(P(x - r * 0.3, gy - 34), r * 0.6).fill(with: Art.rgb(0.45, 0.68, 0.45, 0.8))
        }
        // fence
        Art.line(Art.rgb(0.92, 0.88, 0.80), 2, P(0, gy - 16), P(w, gy - 16))
        Art.line(Art.rgb(0.92, 0.88, 0.80), 2, P(0, gy - 8), P(w, gy - 8))
        var fx: CGFloat = 4
        while fx < w {
            let post = Art.roundedPoly([P(fx - 2.5, gy - 1), P(fx - 2.5, gy - 20), P(fx, gy - 23), P(fx + 2.5, gy - 20), P(fx + 2.5, gy - 1)], radius: 0.6)
            Art.hFill(post, Art.rgb(0.98, 0.95, 0.90), Art.rgb(0.80, 0.76, 0.70))
            fx += 13
        }
        // lawn
        let lawn = NSBezierPath(rect: NSRect(x: 0, y: gy - 4, width: w, height: bounds.height - gy + 4))
        Art.vFill(lawn, Art.rgb(0.45, 0.72, 0.35), Art.rgb(0.30, 0.55, 0.25))
        for i in 0..<70 {
            let x = hash01(i + 640) * w, y = gy - 2 + hash01(i + 641) * (bounds.height - gy)
            let sway = CGFloat(sin(t * 1.5 + Double(i))) * 0.8
            Art.line(Art.rgb(0.55, 0.82, 0.4, 0.8), 0.8, P(x, y), P(x + sway, y - 3.5))
        }
        for i in 0..<9 {
            let x = hash01(i + 660) * w, y = gy + 2 + hash01(i + 661) * 10
            let c = [Art.rgb(1, 0.85, 0.3), Art.rgb(1, 0.55, 0.7), Art.rgb(1, 1, 1)][i % 3]
            for k in 0..<5 { let a = CGFloat(k) / 5 * 2 * .pi; Art.oval(P(x + cos(a) * 1.4, y + sin(a) * 1.4), 1).fill(with: c) }
            Art.oval(P(x, y), 0.8).fill(with: Art.rgb(0.95, 0.7, 0.2))
        }
        // dog house
        let hx = w - 150
        let house = Art.roundedPoly([P(hx - 16, gy + 2), P(hx - 16, gy - 16), P(hx + 16, gy - 16), P(hx + 16, gy + 2)], radius: 1.5)
        Art.vFill(house, Art.rgb(0.75, 0.45, 0.3), Art.rgb(0.55, 0.3, 0.2))
        Art.roundedPoly([P(hx - 20, gy - 15), P(hx, gy - 30), P(hx + 20, gy - 15)], radius: 2).fill(with: Art.rgb(0.6, 0.25, 0.22))
        let door = NSBezierPath()
        door.move(to: P(hx - 6, gy + 2)); door.line(to: P(hx - 6, gy - 6))
        door.appendArc(withCenter: P(hx, gy - 6), radius: 6, startAngle: 180, endAngle: 0); door.line(to: P(hx + 6, gy + 2)); door.close()
        door.fill(with: Art.rgb(0.18, 0.1, 0.08))

        // the others relax
        for o in others {
            switch o.kind {
            case .cat: drawPet(.cat, at: P(70, gy - 22), scale: 0.9, pose: .sleep, seed: 2)
            case .dog: drawPet(.dog, at: P(hx - 30, gy + 8), scale: 1.2, pose: .stand, wag: CGFloat(sin(t * 8)), eyesOpen: true, tongue: true)
            case .bunny:
                drawPet(.bunny, at: P(120, gy + 10), scale: 1.15, pose: .stand, eyesOpen: true, nibble: 1)
            }
        }
        drawPlay()
    }

    /// The pet on duty plays: fetch, butterfly chase or garden hops.
    private func drawPlay() {
        let gy = yardGround + 9, w = bounds.width
        switch pet.kind {
        case .dog:
            let u = (t / 7).truncatingRemainder(dividingBy: 1)
            let x0: CGFloat = 110, x1 = w - 200
            let dx = CGFloat(Art.keys(u, [(0, [Double(x0)]), (0.1, [Double(x0)]), (0.38, [Double(x1)]), (0.46, [Double(x1)]),
                                          (0.74, [Double(x0) + 6]), (1, [Double(x0)])])[0])
            let goingOut = u > 0.1 && u < 0.38, comingBack = u > 0.46 && u < 0.74
            let facingLeft = u >= 0.38 && u < 0.85
            let excited = u > 0.76
            let hop = excited ? CGFloat(abs(sin(t * 9))) * 5 : 0
            let s: CGFloat = 1.35
            drawPet(.dog, at: P(dx, gy), scale: s, facingLeft: facingLeft, pose: goingOut || comingBack ? .run : (hop > 1 ? .jump : .stand),
                    gait: CGFloat(t * 14), wag: CGFloat(sin(t * 16)), hop: hop, eyesOpen: true, tongue: true)
            // the ball
            let L = Look.of(.dog)
            var ball: NSPoint
            if u < 0.16 {
                let k = CGFloat(u / 0.16)
                ball = P(x0 - 10 + (x1 + 10 - (x0 - 10)) * k, gy - 4 - sin(k * .pi) * 30)
            } else if u < 0.38 {
                let k = CGFloat((u - 0.16) / 0.22)
                ball = P(x1 + 10 + k * 4, gy - 3 - abs(sin(k * .pi * 3)) * 8 * (1 - k))
            } else if u < 0.76 {
                let side: CGFloat = facingLeft ? -1 : 1
                ball = P(dx + side * (L.rx * 0.95 + L.head * 1.35) * s, gy - (L.leg + L.ry * 0.55 + L.ry * 0.55) * s)
            } else {
                ball = P(x0 - 10, gy - 3)
            }
            Art.oval(ball, 3.2).fill(with: Art.rgb(0.85, 0.95, 0.25))
            let seam = NSBezierPath(); seam.appendArc(withCenter: P(ball.x - 2, ball.y), radius: 2.6, startAngle: -60, endAngle: 60)
            seam.lineWidth = 0.6; NSColor.white.withAlphaComponent(0.9).setStroke(); seam.stroke()
        case .cat:
            let mid = w * 0.45
            let bx = mid + CGFloat(sin(t * 0.55)) * 140, by = yardGround - 26 + CGFloat(sin(t * 2.3)) * 9
            let cx = mid + CGFloat(sin((t - 0.9) * 0.55)) * 140
            let vel = cos((t - 0.9) * 0.55)
            let pounce = (t / 4.5).truncatingRemainder(dividingBy: 1)
            let hop = pounce > 0.8 ? CGFloat(sin((pounce - 0.8) / 0.2 * .pi)) * 12 : 0
            drawPet(.cat, at: P(cx, gy), scale: 1.35, facingLeft: vel < 0, pose: hop > 1 ? .jump : (abs(vel) > 0.25 ? .run : .stand),
                    gait: CGFloat(t * 12), wag: 0, hop: hop, eyesOpen: true)
            drawButterfly(at: P(bx, by))
        case .bunny:
            let mid = w * 0.45
            let x = mid + CGFloat(sin(t * 0.35)) * 150
            let vel = cos(t * 0.35)
            let k = (t * 1.6).truncatingRemainder(dividingBy: 1)
            let hop = CGFloat(sin(k * .pi)) * 7
            drawPet(.bunny, at: P(x, gy), scale: 1.4, facingLeft: vel < 0, pose: hop > 1 ? .jump : .stand, hop: hop, eyesOpen: true)
            for i in 0..<3 {
                let cx = mid - 120 + CGFloat(i) * 120
                Art.roundedPoly([P(cx - 2, gy - 2), P(cx + 2, gy - 2), P(cx, gy + 5)], radius: 0.8).fill(with: Art.rgb(1, 0.55, 0.15))
                for a in [-0.5, 0, 0.5] as [CGFloat] { Art.line(Art.rgb(0.3, 0.7, 0.3), 1.1, P(cx, gy - 2), P(cx + sin(a) * 4, gy - 7)) }
            }
        }
    }

    private func drawButterfly(at c: NSPoint) {
        let flap = abs(CGFloat(sin(t * 16)))
        for side in [-1, 1] as [CGFloat] {
            Art.oval(P(c.x + side * 2.2 * flap, c.y - 1), 2.4 * flap + 0.4, 2.2).fill(with: Art.rgb(1, 0.6, 0.2, 0.95))
            Art.oval(P(c.x + side * 1.6 * flap, c.y + 1.6), 1.6 * flap + 0.3, 1.4).fill(with: Art.rgb(1, 0.8, 0.3, 0.95))
        }
        Art.line(Art.rgb(0.2, 0.15, 0.1), 0.8, P(c.x, c.y - 2), P(c.x, c.y + 2.5))
    }

    func spawnYardParticles(dt: Double) {
        guard pet.kind == .dog else { return }
        let u = (t / 7).truncatingRemainder(dividingBy: 1)
        if (u > 0.1 && u < 0.38) || (u > 0.46 && u < 0.74), Double.random(in: 0..<1) < 10 * dt {
            let x = CGFloat(Art.keys(u, [(0, [110]), (0.1, [110]), (0.38, [Double(bounds.width - 200)]), (0.46, [Double(bounds.width - 200)]),
                                         (0.74, [116]), (1, [110])])[0])
            particles.add(Particle(x: x, y: yardGround + 8, vx: .random(in: -10...10), vy: .random(in: -14 ... -4), life: 0.9,
                                   color: Art.rgb(0.55, 0.8, 0.4, 0.7), size: 1.4, gravity: 40, decay: 1.2))
        }
    }

    // MARK: Small art

    func drawPaw(at c: NSPoint, size s: CGFloat, color: NSColor) {
        Art.oval(P(c.x, c.y + s * 0.25), s * 0.42, s * 0.34).fill(with: color)
        for (dx, dy) in [(-0.42, -0.2), (-0.15, -0.45), (0.15, -0.45), (0.42, -0.2)] as [(CGFloat, CGFloat)] {
            Art.oval(P(c.x + dx * s, c.y + dy * s), s * 0.14, s * 0.17).fill(with: color)
        }
    }

    func drawPawHeart(center c: NSPoint, size s: CGFloat, color: NSColor) {
        let p = NSBezierPath()
        p.move(to: P(c.x, c.y + s * 0.38))
        p.curve(to: P(c.x - s / 2, c.y - s * 0.1), controlPoint1: P(c.x - s * 0.12, c.y + s * 0.26), controlPoint2: P(c.x - s / 2, c.y + s * 0.12))
        p.curve(to: P(c.x, c.y - s * 0.28), controlPoint1: P(c.x - s / 2, c.y - s * 0.48), controlPoint2: P(c.x - s * 0.06, c.y - s * 0.46))
        p.curve(to: P(c.x + s / 2, c.y - s * 0.1), controlPoint1: P(c.x + s * 0.06, c.y - s * 0.46), controlPoint2: P(c.x + s / 2, c.y - s * 0.48))
        p.curve(to: P(c.x, c.y + s * 0.38), controlPoint1: P(c.x + s / 2, c.y + s * 0.12), controlPoint2: P(c.x + s * 0.12, c.y + s * 0.26))
        Art.vFill(p, Art.shade(color, 0.2), Art.shade(color, -0.2))
    }

    func drawPetsPreview(in r: NSRect) {
        Art.vFill(NSBezierPath(rect: r), Art.rgb(0.30, 0.22, 0.30), Art.rgb(0.42, 0.30, 0.32))
        let fy = r.maxY - 6
        NSBezierPath(rect: NSRect(x: r.minX, y: fy, width: r.width, height: 6)).fill(with: Art.rgb(0.5, 0.34, 0.24))
        let c = P(r.midX - 8, fy)
        Art.oval(P(c.x, fy - 2), 22, 6).fill(with: Art.rgb(0.55, 0.36, 0.55))
        drawPet(.dog, at: P(c.x, fy - 1), scale: 1.0, pose: .sleep)
        let front = Art.oval(P(c.x, fy - 0.5), 22, 3.5)
        front.fill(with: Art.rgb(0.62, 0.42, 0.62))
        drawPet(.cat, at: P(r.maxX - 22, fy), scale: 0.8, pose: .sleep, seed: 2)
        drawZzz(from: P(c.x + 16, fy - 14))
        Art.glow(P(r.minX + 16, r.minY + 10), radius: 20, color: Art.rgb(1, 0.85, 0.5, 0.25))
    }

    func drawSleepingIcon(in r: NSRect) {
        let c = P(r.midX - 4, r.maxY - 5)
        drawPet(pet.kind, at: c, scale: 0.85, pose: .sleep)
        for i in 0..<2 {
            let k = ((t * 0.5) + Double(i) / 2).truncatingRemainder(dividingBy: 1)
            text("z", at: P(c.x + 14 + CGFloat(k) * 6, c.y - 12 - CGFloat(k) * 10), size: 5.5 + CGFloat(k) * 3, weight: .bold,
                 color: NSColor.white.withAlphaComponent(0.85 * sin(k * .pi)))
        }
    }
}
