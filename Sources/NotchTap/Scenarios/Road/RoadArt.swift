import AppKit

enum RoadColors {
    static let asphalt = NSColor(calibratedWhite: 0.22, alpha: 1)
    static let gravel = NSColor(calibratedRed: 0.55, green: 0.52, blue: 0.47, alpha: 1)
    static let dirt = NSColor(calibratedRed: 0.42, green: 0.28, blue: 0.16, alpha: 1)
    static let dirtDark = NSColor(calibratedRed: 0.30, green: 0.20, blue: 0.11, alpha: 1)
    static let grass = NSColor(calibratedRed: 0.16, green: 0.32, blue: 0.15, alpha: 1)
    static let yellow = NSColor(calibratedRed: 0.98, green: 0.76, blue: 0.10, alpha: 1)
    static let yellowDark = NSColor(calibratedRed: 0.80, green: 0.58, blue: 0.05, alpha: 1)
    static let orange = NSColor(calibratedRed: 0.98, green: 0.45, blue: 0.10, alpha: 1)
    static let steel = NSColor(calibratedWhite: 0.55, alpha: 1)
    static let tire = NSColor(calibratedWhite: 0.10, alpha: 1)
    static let glass = NSColor(calibratedRed: 0.55, green: 0.80, blue: 0.95, alpha: 0.9)
    static let skin = NSColor(calibratedRed: 0.93, green: 0.74, blue: 0.58, alpha: 1)
    static let truckBlue = NSColor(calibratedRed: 0.20, green: 0.45, blue: 0.85, alpha: 1)
    static let wood = NSColor(calibratedRed: 0.55, green: 0.38, blue: 0.2, alpha: 1)
    static let jeans = NSColor(calibratedRed: 0.15, green: 0.22, blue: 0.45, alpha: 1)
    static let brick = NSColor(calibratedRed: 0.72, green: 0.16, blue: 0.12, alpha: 1)
}

private typealias C = RoadColors

// MARK: - Construction site

extension RoadScenario {
    var sceneScroll: CGFloat { CGFloat(liveBuilt) * Self.pxPerMeter - bounds.width * 0.42 }
    var frontX: CGFloat { CGFloat(liveBuilt) * Self.pxPerMeter - sceneScroll }

    func spawnSiteParticles() {
        let fx = frontX
        // Worker: every shovel swing throws some dirt backwards
        let wc = Int(t / 1.1)
        if wc != lastWorkerCycle {
            lastWorkerCycle = wc
            let blade = workerBlade(at: fx + 58, t: t)
            for _ in 0..<6 {
                particles.add(Particle(x: blade.x, y: blade.y, vx: .random(in: -90 ... -30), vy: .random(in: -110 ... -60),
                                       life: 0.9, color: C.dirt, size: .random(in: 2...3.2)))
            }
        }
        // Excavator: the bucket bites into the ground
        let dc = Int(t * 1.5 / (2 * .pi) + 0.25)
        if dc != lastDigCycle {
            lastDigCycle = dc
            let b = excavatorBucket(origin: NSPoint(x: fx + 128, y: groundY + 2), t: t, scale: 1)
            for _ in 0..<8 {
                particles.add(Particle(x: b.x, y: groundY, vx: .random(in: -40...60), vy: .random(in: -120 ... -50),
                                       life: 0.8, color: C.dirtDark, size: .random(in: 2...3.5)))
            }
        }
        // Truck dumps gravel
        let tr = truckState(t: t, front: fx)
        if tr.tilt > 0.5, Double.random(in: 0..<1) < 0.7 {
            particles.add(Particle(x: tr.x - 2, y: groundY - 12, vx: .random(in: -30...10), vy: .random(in: -10...20),
                                   life: 0.7, color: C.gravel, size: .random(in: 1.8...3)))
        }
        // Roller: a puff of steam now and then
        if Double.random(in: 0..<1) < 0.06 {
            let rx = rollerX(t: t, front: fx)
            particles.add(Particle(x: rx - 4, y: groundY - 26, vx: .random(in: -10...10), vy: -30,
                                   life: 0.8, color: NSColor(calibratedWhite: 0.8, alpha: 0.5), size: 3))
        }
    }

    func drawSite(alpha: Double, working: Bool, celebrate: Bool = false, resting: Bool = false) {
        guard let p = project else { return }
        let scroll = sceneScroll
        let fx = frontX
        let gy = groundY
        let roadH: CGFloat = 13
        let startX = -scroll                                         // point A on screen
        let endX = CGFloat(p.length) * Self.pxPerMeter - scroll      // point B on screen

        withAlpha(alpha) {
            // Hills in the background (parallax)
            let hills = NSBezierPath()
            hills.move(to: NSPoint(x: 0, y: gy))
            var x: CGFloat = 0
            while x <= bounds.width + 4 {
                let wx = x + scroll * 0.3
                let h = 14 + 9 * sin(wx * 0.021) + 6 * sin(wx * 0.057 + 1.3)
                hills.line(to: NSPoint(x: x, y: gy - h))
                x += 4
            }
            hills.line(to: NSPoint(x: bounds.width, y: gy)); hills.close()
            NSColor(calibratedRed: 0.10, green: 0.16, blue: 0.12, alpha: 1).setFill()
            hills.fill()

            // Grass below the road
            C.grass.setFill()
            NSRect(x: 0, y: gy + roadH, width: bounds.width, height: bounds.height - gy - roadH).fill()

            // Unbuilt part: dirt with pebbles
            C.dirt.setFill()
            NSRect(x: 0, y: gy, width: bounds.width, height: roadH).fill()
            let firstCell = Int(floor(scroll / 9)), lastCell = Int(ceil((scroll + bounds.width) / 9))
            for i in firstCell...lastCell {
                let sx = CGFloat(i) * 9 - scroll + hash01(i) * 6
                guard sx > fx + 6 else { continue }
                C.dirtDark.setFill()
                let sz = 1.5 + hash01(i * 7) * 2.5
                NSBezierPath(ovalIn: NSRect(x: sx, y: gy + 2 + hash01(i * 3) * (roadH - 5), width: sz * 1.3, height: sz)).fill()
            }

            // Gravel base ahead of the asphalt
            if working {
                C.gravel.setFill()
                NSRect(x: fx, y: gy, width: 30, height: roadH).fill()
            }

            // Asphalt from A to the front
            let aStart = max(0, startX)
            if fx > aStart {
                C.asphalt.setFill()
                NSRect(x: aStart, y: gy, width: fx - aStart, height: roadH).fill()
                NSColor(calibratedWhite: 0.85, alpha: 0.7).setFill()
                NSRect(x: aStart, y: gy, width: fx - aStart, height: 1).fill()
                NSRect(x: aStart, y: gy + roadH - 1, width: fx - aStart, height: 1).fill()
                // dashed line (slightly behind the front, as if freshly painted)
                NSColor.systemYellow.withAlphaComponent(0.9).setFill()
                let dash: CGFloat = 30
                var wx = floor((scroll + aStart) / dash) * dash
                while wx - scroll < fx - 40 {
                    let sx = wx - scroll
                    if sx >= aStart { NSRect(x: sx, y: gy + roadH / 2 - 0.75, width: 14, height: 1.5).fill() }
                    wx += dash
                }
            }

            // Sign A and flag B
            if startX > -40 && startX < bounds.width + 40 { drawSign(x: startX - 6, label: p.from, color: .systemBlue) }
            if endX > -40 && endX < bounds.width + 40 { drawFlag(x: endX + 4) }

            if !celebrate {
                drawCone(x: fx + 22, y: gy + 1)
                drawCone(x: fx + 190, y: gy + 1)
            }

            // Machines and people (back to front)
            if working {
                let truck = truckState(t: t, front: fx)
                drawTruck(x: truck.x, y: gy + 1, tilt: truck.tilt)
            } else if !celebrate {
                drawTruck(x: fx - 120, y: gy + 1, tilt: 0)
            }
            drawRoller(x: working ? rollerX(t: t, front: fx) : fx - 40, y: gy + roadH - 2)
            drawExcavator(origin: NSPoint(x: fx + 128, y: gy + 2), t: working ? t : 0, scale: 1, working: working)

            if resting {
                // shovel stuck in the ground while the worker is at lunch
                stroke(C.wood, 1.4, [NSPoint(x: fx + 58, y: gy + 4), NSPoint(x: fx + 64, y: gy - 10)])
                C.steel.setFill()
                NSBezierPath(ovalIn: NSRect(x: fx + 55.5, y: gy + 1, width: 5, height: 4)).fill()
            } else {
                drawWorker(x: fx + 58, y: gy + 3, t: t, working: working, waving: !working)
            }

            if celebrate {
                // A car drives along the new road
                let span = max(80, fx - max(0, startX))
                let cx = max(0, startX) + CGFloat((CACurrentMediaTime() - celebrateStart) * 70)
                    .truncatingRemainder(dividingBy: span + 40) - 20
                drawCar(x: cx, y: gy + 6)
            }
        }
    }

    // Truck: arrives from the left, dumps gravel at the front, drives back.
    func truckState(t: Double, front: CGFloat) -> (x: CGFloat, tilt: CGFloat) {
        let T = 9.0
        let ph = t.truncatingRemainder(dividingBy: T) / T
        let far = front - 330, near = front - 6
        if ph < 0.3 { return (far + (near - far) * smooth01(ph / 0.3), 0) }
        if ph < 0.55 { return (near, CGFloat(sin((ph - 0.3) / 0.25 * .pi))) }
        return (near + (far - near) * smooth01((ph - 0.55) / 0.45), 0)
    }

    func rollerX(t: Double, front: CGFloat) -> CGFloat { front - 42 + 14 * CGFloat(sin(t * 0.9)) }

    // MARK: Characters and machines (y grows downward)

    func drawWorkerBody(x: CGFloat, y: CGFloat, hip: NSPoint, shoulder: NSPoint, leftFoot: CGFloat, rightFoot: CGFloat) {
        stroke(C.jeans, 2.2, [hip, NSPoint(x: x + leftFoot, y: y)], [hip, NSPoint(x: x + rightFoot, y: y)])
        C.tire.setFill()
        NSRect(x: x + leftFoot - 1.5, y: y - 1.5, width: 3.5, height: 1.8).fill()
        NSRect(x: x + rightFoot - 1.5, y: y - 1.5, width: 3.5, height: 1.8).fill()
        C.orange.setFill()
        NSBezierPath(roundedRect: NSRect(x: x - 3, y: shoulder.y, width: 6.5, height: hip.y - shoulder.y + 1),
                     xRadius: 1.5, yRadius: 1.5).fill()
        NSColor(calibratedWhite: 0.95, alpha: 0.9).setFill()
        NSRect(x: x - 3, y: shoulder.y + 4, width: 6.5, height: 1).fill()   // reflective stripe
        drawHead(x: x, shoulderY: shoulder.y)
    }

    func drawHead(x: CGFloat, shoulderY: CGFloat) {
        C.skin.setFill()
        NSBezierPath(ovalIn: NSRect(x: x - 2.6, y: shoulderY - 6.2, width: 5.6, height: 5.6)).fill()
        C.yellow.setFill()
        let helmet = NSBezierPath()
        helmet.appendArc(withCenter: NSPoint(x: x + 0.2, y: shoulderY - 3.6), radius: 3.4, startAngle: 180, endAngle: 0, clockwise: false)
        helmet.close(); helmet.fill()
        NSRect(x: x - 3.8, y: shoulderY - 4, width: 8.2, height: 1.1).fill()
    }

    func drawWorker(x: CGFloat, y: CGFloat, t: Double, working: Bool, waving: Bool) {
        let bob = working ? CGFloat(sin(t * 2 * .pi / 1.1)) * 0.8 : 0
        let hip = NSPoint(x: x, y: y - 8 + bob * 0.3)
        let shoulder = NSPoint(x: x + 0.5, y: y - 16 + bob)
        drawWorkerBody(x: x, y: y, hip: hip, shoulder: shoulder, leftFoot: -2.5, rightFoot: 2.5)

        if waving {
            let a = -1.9 + 0.4 * sin(t * 8)
            let hand = NSPoint(x: shoulder.x + 8 * CGFloat(cos(a)), y: shoulder.y + 8 * CGFloat(sin(a)))
            stroke(C.orange, 2, [NSPoint(x: shoulder.x + 1, y: shoulder.y + 1), hand])
            C.skin.setFill(); NSBezierPath(ovalIn: NSRect(x: hand.x - 1.3, y: hand.y - 1.3, width: 2.6, height: 2.6)).fill()
            return
        }
        // shovel
        let blade = workerBlade(at: x, t: working ? t : 0.3, shoulderY: shoulder.y)
        let grip = NSPoint(x: shoulder.x + 2, y: shoulder.y + 2)
        stroke(C.wood, 1.4, [grip, blade])
        stroke(C.orange, 2, [NSPoint(x: shoulder.x, y: shoulder.y + 1),
                             NSPoint(x: (grip.x + blade.x) / 2, y: (grip.y + blade.y) / 2)])
        C.steel.setFill()
        NSBezierPath(ovalIn: NSRect(x: blade.x - 2.2, y: blade.y - 1.6, width: 4.4, height: 3.6)).fill()
    }

    /// Tip of the worker's shovel.
    func workerBlade(at x: CGFloat, t: Double, shoulderY: CGFloat? = nil) -> NSPoint {
        let sy = shoulderY ?? (groundY + 3 - 16)
        let a = 0.55 + 0.75 * sin(t * 2 * .pi / 1.1)
        let len: CGFloat = 13
        return NSPoint(x: x + 2 + len * CGFloat(cos(a)), y: sy + 2 + len * CGFloat(sin(a)))
    }

    func excavatorArm(t: Double) -> (a1: Double, a2: Double) {
        let w = t * 1.5
        let a1 = -0.95 + 0.42 * sin(w)
        return (a1, a1 + 1.75 + 0.55 * sin(w + 1.1))
    }

    func excavatorBucket(origin o: NSPoint, t: Double, scale s: CGFloat) -> NSPoint {
        let (a1, a2) = excavatorArm(t: t)
        let pivot = NSPoint(x: o.x + 9 * s, y: o.y - 21 * s)
        let p1 = NSPoint(x: pivot.x + 27 * s * CGFloat(cos(a1)), y: pivot.y + 27 * s * CGFloat(sin(a1)))
        return NSPoint(x: p1.x + 23 * s * CGFloat(cos(a2)), y: p1.y + 23 * s * CGFloat(sin(a2)))
    }

    func drawExcavator(origin o: NSPoint, t: Double, scale s: CGFloat, working: Bool) {
        func R(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
            NSRect(x: o.x + x * s, y: o.y + y * s, width: w * s, height: h * s)
        }
        // tracks
        C.tire.setFill()
        NSBezierPath(roundedRect: R(-22, -8, 44, 8), xRadius: 4 * s, yRadius: 4 * s).fill()
        NSColor(calibratedWhite: 0.35, alpha: 1).setFill()
        let roll = CGFloat((working ? t * 6 : 0).truncatingRemainder(dividingBy: 1))
        for i in 0..<6 {
            NSBezierPath(ovalIn: R(-18 + CGFloat(i) * 7.2 + roll - 1.6, -5.6, 3.2, 3.2)).fill()
        }
        // body (sways slightly while working)
        let sway = working ? CGFloat(sin(t * 1.5 + 0.5)) * 0.6 : 0
        C.yellowDark.setFill()
        NSBezierPath(roundedRect: R(-20, -21 + sway, 10, 12), xRadius: 2 * s, yRadius: 2 * s).fill()  // counterweight
        C.yellow.setFill()
        NSBezierPath(roundedRect: R(-14, -21 + sway, 26, 13), xRadius: 2 * s, yRadius: 2 * s).fill()
        NSBezierPath(roundedRect: R(-14, -33 + sway, 13, 13), xRadius: 2 * s, yRadius: 2 * s).fill()   // cab
        C.glass.setFill()
        NSBezierPath(roundedRect: R(-12, -31 + sway, 9, 7), xRadius: 1 * s, yRadius: 1 * s).fill()
        C.tire.setFill(); NSRect(x: o.x - 17 * s, y: o.y + (-27 + sway) * s, width: 1.6 * s, height: 6 * s).fill()

        // arm: boom + stick + bucket
        let (a1, a2) = excavatorArm(t: t)
        let pivot = NSPoint(x: o.x + 9 * s, y: o.y + (-21 + sway) * s)
        let p1 = NSPoint(x: pivot.x + 27 * s * CGFloat(cos(a1)), y: pivot.y + 27 * s * CGFloat(sin(a1)))
        let p2 = NSPoint(x: p1.x + 23 * s * CGFloat(cos(a2)), y: p1.y + 23 * s * CGFloat(sin(a2)))
        stroke(C.yellowDark, 5 * s, [pivot, p1])
        stroke(C.yellow, 3.6 * s, [pivot, p1])
        stroke(C.yellowDark, 3.2 * s, [p1, p2])
        stroke(C.steel, 1.2 * s, [NSPoint(x: o.x + 4 * s, y: o.y - 12 * s),
                                  NSPoint(x: (pivot.x + p1.x) / 2, y: (pivot.y + p1.y) / 2)])
        let ba = a2 + 1.2
        let bucket = NSBezierPath()
        bucket.move(to: p2)
        bucket.line(to: NSPoint(x: p2.x + 8 * s * CGFloat(cos(ba)), y: p2.y + 8 * s * CGFloat(sin(ba))))
        bucket.line(to: NSPoint(x: p2.x + 7 * s * CGFloat(cos(a2 - 0.3)), y: p2.y + 7 * s * CGFloat(sin(a2 - 0.3))))
        bucket.close()
        NSColor(calibratedWhite: 0.3, alpha: 1).setFill(); bucket.fill()
        if working && sin(t * 1.5) < -0.2 {
            C.dirt.setFill()
            NSBezierPath(ovalIn: NSRect(x: p2.x - 2.5 * s, y: p2.y - 2.5 * s, width: 5 * s, height: 4 * s)).fill()
        }
    }

    func drawTruck(x: CGFloat, y: CGFloat, tilt: CGFloat) {
        // x = front of the truck (facing right)
        let rear = x - 46
        NSColor(calibratedWhite: 0.25, alpha: 1).setFill()
        NSRect(x: rear, y: y - 9, width: 46, height: 3).fill()
        C.truckBlue.setFill()
        NSBezierPath(roundedRect: NSRect(x: x - 13, y: y - 22, width: 13, height: 14), xRadius: 2.5, yRadius: 2.5).fill()
        C.glass.setFill()
        NSBezierPath(roundedRect: NSRect(x: x - 7, y: y - 20, width: 5.5, height: 6), xRadius: 1, yRadius: 1).fill()
        NSColor.systemYellow.setFill()
        NSRect(x: x - 1.5, y: y - 11, width: 1.5, height: 2).fill()
        // dump bed (rotates around its rear bottom corner)
        NSGraphicsContext.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: rear, yBy: y - 9)
        tr.rotate(byRadians: -0.6 * tilt)
        tr.concat()
        C.orange.setFill()
        let bed = NSBezierPath()
        bed.move(to: NSPoint(x: 0, y: 0)); bed.line(to: NSPoint(x: 31, y: 0))
        bed.line(to: NSPoint(x: 32, y: -12)); bed.line(to: NSPoint(x: -1, y: -12)); bed.close()
        bed.fill()
        NSColor(calibratedRed: 0.8, green: 0.3, blue: 0.05, alpha: 1).setFill()
        for rx in [4.0, 15.0, 26.0] as [CGFloat] { NSRect(x: rx, y: -9, width: 1.2, height: 7).fill() }
        if tilt < 0.95 {
            C.gravel.setFill()
            let load = NSBezierPath()
            load.move(to: NSPoint(x: 1, y: -12))
            load.curve(to: NSPoint(x: 30, y: -12),
                       controlPoint1: NSPoint(x: 8, y: -18 + tilt * 5), controlPoint2: NSPoint(x: 22, y: -18 + tilt * 5))
            load.close(); load.fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        for wx in [rear + 8, rear + 20, x - 7] {
            C.tire.setFill(); NSBezierPath(ovalIn: NSRect(x: wx - 4, y: y - 8, width: 8, height: 8)).fill()
            C.steel.setFill(); NSBezierPath(ovalIn: NSRect(x: wx - 1.6, y: y - 5.6, width: 3.2, height: 3.2)).fill()
        }
    }

    func drawRoller(x: CGFloat, y: CGFloat) {
        let drum = NSRect(x: x + 6, y: y - 14, width: 14, height: 14)
        C.steel.setFill(); NSBezierPath(ovalIn: drum).fill()
        NSColor(calibratedWhite: 0.38, alpha: 1).setFill()
        NSBezierPath(ovalIn: drum.insetBy(dx: 4, dy: 4)).fill()
        C.yellowDark.setFill()
        NSRect(x: x + 4, y: y - 17, width: 18, height: 3).fill()
        C.yellow.setFill()
        NSBezierPath(roundedRect: NSRect(x: x - 16, y: y - 16, width: 22, height: 9), xRadius: 2, yRadius: 2).fill()
        stroke(C.tire, 1.3, [NSPoint(x: x - 13, y: y - 16), NSPoint(x: x - 13, y: y - 27)],
               [NSPoint(x: x - 3, y: y - 16), NSPoint(x: x - 3, y: y - 27)])
        C.yellow.setFill(); NSRect(x: x - 15, y: y - 29, width: 14, height: 2.4).fill()
        C.skin.setFill(); NSBezierPath(ovalIn: NSRect(x: x - 10, y: y - 23, width: 4, height: 4)).fill()
        C.orange.setFill(); NSRect(x: x - 10.5, y: y - 19.5, width: 5, height: 4).fill()
        C.tire.setFill(); NSBezierPath(ovalIn: NSRect(x: x - 16, y: y - 10, width: 10, height: 10)).fill()
        C.steel.setFill(); NSBezierPath(ovalIn: NSRect(x: x - 13, y: y - 7, width: 4, height: 4)).fill()
        let blink = sin(CACurrentMediaTime() * 9) > 0
        (blink ? NSColor.systemOrange : NSColor(calibratedRed: 0.5, green: 0.25, blue: 0, alpha: 1)).setFill()
        NSBezierPath(ovalIn: NSRect(x: x - 9.5, y: y - 32, width: 3, height: 3)).fill()
    }

    func drawCone(x: CGFloat, y: CGFloat) {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: x - 3.5, y: y)); p.line(to: NSPoint(x: x + 3.5, y: y)); p.line(to: NSPoint(x: x, y: y - 10)); p.close()
        C.orange.setFill(); p.fill()
        NSColor.white.setFill(); NSRect(x: x - 1.8, y: y - 5.5, width: 3.6, height: 1.4).fill()
        C.orange.setFill(); NSRect(x: x - 4.5, y: y - 1, width: 9, height: 1.5).fill()
    }

    func drawSign(x: CGFloat, label: String, color: NSColor) {
        stroke(C.steel, 1.2, [NSPoint(x: x, y: groundY + 2), NSPoint(x: x, y: groundY - 22)])
        let s = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 8, weight: .bold),
                                                                .foregroundColor: NSColor.white])
        let w = s.size().width + 8
        color.setFill()
        NSBezierPath(roundedRect: NSRect(x: x - w / 2, y: groundY - 32, width: w, height: 11), xRadius: 2, yRadius: 2).fill()
        s.draw(at: NSPoint(x: x - w / 2 + 4, y: groundY - 32))
    }

    func drawFlag(x: CGFloat) {
        stroke(.white, 1.2, [NSPoint(x: x, y: groundY + 2), NSPoint(x: x, y: groundY - 30)])
        let wave = CGFloat(sin(CACurrentMediaTime() * 4)) * 1.5
        for r in 0..<3 { for c in 0..<4 {
            ((r + c) % 2 == 0 ? NSColor.white : NSColor.black).setFill()
            NSRect(x: x + CGFloat(c) * 3, y: groundY - 30 + CGFloat(r) * 3 + (c % 2 == 0 ? 0 : wave * 0.4),
                   width: 3, height: 3).fill()
        } }
    }

    func drawCar(x: CGFloat, y: CGFloat) {
        NSColor.systemRed.setFill()
        NSBezierPath(roundedRect: NSRect(x: x - 12, y: y - 8, width: 24, height: 6), xRadius: 2, yRadius: 2).fill()
        NSBezierPath(roundedRect: NSRect(x: x - 7, y: y - 13, width: 13, height: 6), xRadius: 2.5, yRadius: 2.5).fill()
        C.glass.setFill()
        NSRect(x: x - 5, y: y - 11.5, width: 4, height: 3.5).fill()
        NSRect(x: x + 0.5, y: y - 11.5, width: 4, height: 3.5).fill()
        C.tire.setFill()
        NSBezierPath(ovalIn: NSRect(x: x - 9, y: y - 4.5, width: 5.5, height: 5.5)).fill()
        NSBezierPath(ovalIn: NSRect(x: x + 4, y: y - 4.5, width: 5.5, height: 5.5)).fill()
        NSColor.systemYellow.setFill(); NSRect(x: x + 11, y: y - 7, width: 1.5, height: 2).fill()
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
                C.grass.setFill(); NSRect(x: 0, y: gy + 13, width: bounds.width, height: bounds.height - gy - 13).fill()
                C.asphalt.setFill(); NSRect(x: 0, y: gy, width: bounds.width, height: 13).fill()
            }
        }

        let shopX = bounds.width - 150
        let doorX = shopX + 81
        let siteX = hasRoad ? frontX + 58 : 40
        let p = progress

        var workerX: CGFloat? = nil
        var facingLeft = false
        var cup = false
        if p < 0.13 {
            workerX = siteX + (doorX - siteX) * smooth01(p / 0.13)
        } else if p >= 0.87 {
            workerX = doorX + (siteX - doorX) * smooth01((p - 0.87) / 0.13)
            facingLeft = true; cup = true
        }
        let inside = workerX == nil
        let doorOpen = workerX.map { abs($0 - doorX) < 7 } ?? false
        let eatK = max(0, min(1, (p - 0.13) / 0.74))

        withAlpha(alpha) {
            drawBurgerShop(x: shopX, y: gy, inside: inside, doorOpen: doorOpen, eatK: eatK)
            if let wx = workerX {
                let moving = (p < 0.13 && p > 0.001) || (p >= 0.87 && p < 0.999)
                drawWalker(x: wx, y: gy + 3, t: t, moving: moving, facingLeft: facingLeft, cup: cup)
            }
        }
    }

    func drawBurgerShop(x: CGFloat, y: CGFloat, inside: Bool, doorOpen: Bool, eatK: Double) {
        let w: CGFloat = 112, h: CGFloat = 34
        NSColor(calibratedWhite: 0.45, alpha: 1).setFill()
        NSRect(x: x - 8, y: y - 2, width: w + 16, height: 2).fill()                  // sidewalk
        C.brick.setFill()
        NSRect(x: x, y: y - h, width: w, height: h - 2).fill()                          // building
        NSColor(calibratedRed: 0.55, green: 0.1, blue: 0.08, alpha: 1).setFill()
        NSRect(x: x, y: y - h, width: w, height: 3).fill()
        // striped awning with a scalloped edge
        let awY = y - h - 7
        for i in 0..<12 {
            (i % 2 == 0 ? NSColor.systemYellow : NSColor.white).setFill()
            let sx = x - 4 + CGFloat(i) * 10
            NSRect(x: sx, y: awY, width: 10, height: 7).fill()
            NSBezierPath(ovalIn: NSRect(x: sx, y: awY + 4, width: 10, height: 6)).fill()
        }
        // shop window with warm light
        let win = NSRect(x: x + 8, y: y - 27, width: 60, height: 19)
        NSColor(calibratedRed: 1, green: 0.84, blue: 0.5, alpha: 0.95).setFill()
        NSBezierPath(roundedRect: win, xRadius: 2, yRadius: 2).fill()
        NSColor(calibratedRed: 0.55, green: 0.32, blue: 0.15, alpha: 1).setFill()
        NSRect(x: win.minX + 4, y: win.maxY - 6, width: win.width - 8, height: 1.5).fill()   // counter
        if inside {
            let hx = win.minX + 22
            let chew = CGFloat(sin(CACurrentMediaTime() * 7)) * 0.6
            C.orange.setFill()
            NSBezierPath(roundedRect: NSRect(x: hx - 3.5, y: win.maxY - 12, width: 7, height: 7), xRadius: 1.5, yRadius: 1.5).fill()
            drawHead(x: hx, shoulderY: win.maxY - 11.3 + chew)
            drawBurger(at: NSPoint(x: hx + 8, y: win.maxY - 13), scale: 0.9, left: 1 - eatK * 0.9)
            NSColor.systemRed.setFill(); NSRect(x: win.minX + 44, y: win.maxY - 13, width: 4, height: 7).fill()
            NSColor.white.setFill(); NSRect(x: win.minX + 46, y: win.maxY - 16, width: 0.8, height: 4).fill()
            if sin(CACurrentMediaTime() * 1.3) > 0.2 {
                let b = NSRect(x: hx - 6, y: y - h - 26, width: 34, height: 13)
                NSColor.white.setFill()
                NSBezierPath(roundedRect: b, xRadius: 6, yRadius: 6).fill()
                let tail = NSBezierPath()
                tail.move(to: NSPoint(x: b.minX + 8, y: b.maxY - 1)); tail.line(to: NSPoint(x: b.minX + 14, y: b.maxY - 1))
                tail.line(to: NSPoint(x: b.minX + 7, y: b.maxY + 5)); tail.close(); tail.fill()
                text("yum!", at: NSPoint(x: b.midX, y: b.midY), size: 8, weight: .heavy, color: .black)
            }
        }
        // door
        let door = NSRect(x: x + 75, y: y - 27, width: 13, height: 25)
        let doorBlue = NSColor(calibratedRed: 0.25, green: 0.35, blue: 0.45, alpha: 1)
        (doorOpen ? NSColor(calibratedRed: 1, green: 0.9, blue: 0.6, alpha: 1) : doorBlue).setFill()
        door.fill()
        if doorOpen { doorBlue.setFill(); NSRect(x: door.minX, y: door.minY, width: 3, height: door.height).fill() }
        NSColor.white.setFill(); NSRect(x: door.maxX - 3.5, y: door.midY, width: 1.5, height: 1.5).fill()
        // pole and lit sign
        stroke(C.steel, 1.5, [NSPoint(x: x - 10, y: y), NSPoint(x: x - 10, y: y - 52)])
        let sign = NSRect(x: x - 34, y: y - 66, width: 48, height: 15)
        let flicker = sin(CACurrentMediaTime() * 3) > -0.9
        NSColor.systemYellow.withAlphaComponent(flicker ? 0.25 : 0.05).setFill()
        NSBezierPath(roundedRect: sign.insetBy(dx: -3, dy: -3), xRadius: 6, yRadius: 6).fill()
        C.brick.setFill()
        NSBezierPath(roundedRect: sign, xRadius: 4, yRadius: 4).fill()
        text("BURGER", at: NSPoint(x: sign.midX + 5, y: sign.midY), size: 8, weight: .black,
             color: flicker ? .systemYellow : NSColor(calibratedRed: 0.6, green: 0.5, blue: 0.1, alpha: 1))
        drawBurger(at: NSPoint(x: sign.minX + 7, y: sign.midY), scale: 0.75, left: 1)
    }

    /// Burger; `left` = how much is left (1 = whole).
    func drawBurger(at c: NSPoint, scale s: CGFloat, left: Double) {
        let w = 10 * s
        let bun = NSColor(calibratedRed: 0.85, green: 0.58, blue: 0.25, alpha: 1)
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: c.x - w / 2 - 1, y: c.y - 10 * s, width: (w + 2) * CGFloat(left), height: 20 * s).clip()
        bun.setFill()
        let top = NSBezierPath()
        top.appendArc(withCenter: NSPoint(x: c.x, y: c.y - 1 * s), radius: w / 2, startAngle: 180, endAngle: 0, clockwise: false)
        top.close(); top.fill()
        NSColor.systemGreen.setFill(); NSRect(x: c.x - w / 2, y: c.y - 1 * s, width: w, height: 1.2 * s).fill()
        NSColor(calibratedRed: 0.4, green: 0.2, blue: 0.1, alpha: 1).setFill()
        NSRect(x: c.x - w / 2, y: c.y + 0.2 * s, width: w, height: 2 * s).fill()
        bun.setFill()
        NSBezierPath(roundedRect: NSRect(x: c.x - w / 2, y: c.y + 2.2 * s, width: w, height: 2.2 * s),
                     xRadius: 1 * s, yRadius: 1 * s).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Worker walking (no shovel), optionally holding a cup.
    func drawWalker(x: CGFloat, y: CGFloat, t: Double, moving: Bool, facingLeft: Bool, cup: Bool) {
        NSGraphicsContext.saveGraphicsState()
        if facingLeft {
            let tr = NSAffineTransform()
            tr.translateX(by: x, yBy: 0); tr.scaleX(by: -1, yBy: 1); tr.translateX(by: -x, yBy: 0)
            tr.concat()
        }
        let ph = CGFloat(moving ? sin(t * 11) : 0)
        let bob = moving ? CGFloat(abs(sin(t * 11))) * -0.8 : 0
        let hip = NSPoint(x: x, y: y - 8 + bob)
        let shoulder = NSPoint(x: x + 0.5, y: y - 16 + bob)
        stroke(C.orange, 2, [NSPoint(x: shoulder.x, y: shoulder.y + 1), NSPoint(x: shoulder.x - 3 * ph, y: shoulder.y + 7)])
        drawWorkerBody(x: x, y: y, hip: hip, shoulder: shoulder, leftFoot: 3.5 * ph, rightFoot: -3.5 * ph)
        let hand = cup ? NSPoint(x: shoulder.x + 5, y: shoulder.y + 4) : NSPoint(x: shoulder.x + 3 * ph, y: shoulder.y + 7)
        stroke(C.orange, 2, [NSPoint(x: shoulder.x + 1, y: shoulder.y + 1), hand])
        if cup {
            NSColor.systemRed.setFill(); NSRect(x: hand.x - 1, y: hand.y - 5, width: 4, height: 6).fill()
            NSColor.white.setFill(); NSRect(x: hand.x - 1, y: hand.y - 3, width: 4, height: 1).fill()
            stroke(.white, 0.8, [NSPoint(x: hand.x + 1.5, y: hand.y - 5), NSPoint(x: hand.x + 2.5, y: hand.y - 8)])
        }
        NSGraphicsContext.restoreGraphicsState()
    }
}
