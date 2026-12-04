import AppKit

private enum Col {
    static let wall = NSColor(calibratedRed: 0.05, green: 0.09, blue: 0.10, alpha: 1)
    static let floor = NSColor(calibratedRed: 0.14, green: 0.21, blue: 0.23, alpha: 1)
    static let scrub = NSColor(calibratedRed: 0.22, green: 0.62, blue: 0.62, alpha: 1)
    static let scrubDark = NSColor(calibratedRed: 0.14, green: 0.45, blue: 0.46, alpha: 1)
    static let nurse = NSColor(calibratedRed: 0.62, green: 0.45, blue: 0.78, alpha: 1)
    static let nurseDark = NSColor(calibratedRed: 0.46, green: 0.32, blue: 0.60, alpha: 1)
    static let mask = NSColor(calibratedRed: 0.80, green: 0.92, blue: 0.96, alpha: 1)
    static let glove = NSColor(calibratedRed: 0.65, green: 0.85, blue: 0.98, alpha: 1)
    static let skin = NSColor(calibratedRed: 0.93, green: 0.74, blue: 0.58, alpha: 1)
    static let hair = NSColor(calibratedRed: 0.35, green: 0.22, blue: 0.12, alpha: 1)
    static let drape = NSColor(calibratedRed: 0.24, green: 0.55, blue: 0.45, alpha: 1)
    static let drapeDark = NSColor(calibratedRed: 0.17, green: 0.42, blue: 0.34, alpha: 1)
    static let steel = NSColor(calibratedWhite: 0.62, alpha: 1)
    static let steelDark = NSColor(calibratedWhite: 0.38, alpha: 1)
    static let ecg = NSColor(calibratedRed: 0.3, green: 1, blue: 0.5, alpha: 1)
}

extension DoctorScenario {
    enum DoctorPose { case prep, operate, stitch, wave, away }

    // MARK: Layout (y grows downward)

    var floorY: CGFloat { bounds.height - 6 }
    var tableTop: CGFloat { floorY - 20 }
    var drapeTop: CGFloat { tableTop - 12 }
    var docX: CGFloat { bounds.midX + 8 }
    var nurseX: CGFloat { bounds.midX + 98 }
    var zone: NSPoint { NSPoint(x: bounds.midX + 6, y: drapeTop + 1) }
    var coffeeX: CGFloat { bounds.width - 60 }
    var shoulderY: CGFloat { floorY - 36 }

    var isDrinking: Bool { phase == .rest && progress >= 0.12 && progress < 0.88 }

    private func hands(_ pose: DoctorPose) -> (NSPoint, NSPoint) {
        let fy = floorY, z = zone
        switch pose {
        case .prep:
            let s = CGFloat(sin(t * 3)) * 0.6
            return (NSPoint(x: docX - 8, y: fy - 47 + s), NSPoint(x: docX + 8, y: fy - 47 - s))
        case .operate:
            return (NSPoint(x: z.x - 5 + 2 * CGFloat(sin(t * 4)), y: z.y - 2 + 1.5 * CGFloat(cos(t * 5))),
                    NSPoint(x: z.x + 6 + 3 * CGFloat(sin(t * 6 + 1)), y: z.y - 3 + 2 * CGFloat(cos(t * 6))))
        case .stitch:
            return (NSPoint(x: z.x - 6, y: z.y - 2),
                    NSPoint(x: z.x + 4 + 5 * CGFloat(cos(t * 4)), y: z.y - 5 + 4 * CGFloat(sin(t * 4))))
        case .wave:
            let a = -1.9 + 0.4 * sin(t * 8)
            return (NSPoint(x: docX - 7, y: fy - 26),
                    NSPoint(x: docX + 4 + 10 * CGFloat(cos(a)), y: shoulderY + 10 * CGFloat(sin(a))))
        case .away:
            return (.zero, .zero)
        }
    }

    func toolTip() -> NSPoint {
        let (_, rh) = hands(.operate)
        return NSPoint(x: rh.x + 3, y: rh.y + 3)
    }

    var cupPosition: NSPoint {
        let x = coffeeX - 22
        let toMouth = sin(t * 0.9) > 0.5
        return toMouth ? NSPoint(x: x + 4, y: floorY - 45) : NSPoint(x: x + 6, y: floorY - 30)
    }

    // MARK: Operating room

    func drawRoom(lamp: CGFloat) {
        Col.wall.setFill()
        NSRect(x: 0, y: dropTop, width: bounds.width, height: floorY - dropTop).fill()
        Col.scrubDark.withAlphaComponent(0.25).setFill()
        NSRect(x: 0, y: floorY - 30, width: bounds.width, height: 1).fill()
        Col.floor.setFill()
        NSRect(x: 0, y: floorY, width: bounds.width, height: bounds.height - floorY).fill()
        NSColor(calibratedWhite: 1, alpha: 0.05).setFill()
        var x: CGFloat = 0
        while x < bounds.width { NSRect(x: x, y: floorY, width: 1, height: 6).fill(); x += 18 }

        guard lamp > 0 else { return }
        // Surgical lamp and light
        stroke(Col.steelDark, 2, [NSPoint(x: bounds.midX + 52, y: dropTop), NSPoint(x: bounds.midX + 52, y: dropTop + 12),
                                   NSPoint(x: bounds.midX + 8, y: dropTop + 27)])
        let cone = NSBezierPath()
        cone.move(to: NSPoint(x: bounds.midX - 4, y: dropTop + 33))
        cone.line(to: NSPoint(x: bounds.midX + 18, y: dropTop + 33))
        cone.line(to: NSPoint(x: bounds.midX + 36, y: drapeTop))
        cone.line(to: NSPoint(x: bounds.midX - 24, y: drapeTop))
        cone.close()
        NSColor(calibratedRed: 1, green: 0.95, blue: 0.75, alpha: 0.10 * lamp).setFill()
        cone.fill()
        Col.steel.setFill()
        NSBezierPath(ovalIn: NSRect(x: bounds.midX - 9, y: dropTop + 25, width: 32, height: 9)).fill()
        NSColor(calibratedRed: 1, green: 0.95, blue: 0.7, alpha: 0.4 + 0.6 * lamp).setFill()
        NSBezierPath(ovalIn: NSRect(x: bounds.midX - 3, y: dropTop + 30, width: 20, height: 4)).fill()
    }

    func drawOperatingRoom(doctor: DoctorPose, awake: Bool, mask: Bool, incision: CGFloat, stitches: Int, bandage: Bool) {
        drawMonitor(bpm: awake ? 80 : 72)
        drawIV()
        if doctor != .away { drawDoctorBody(x: docX, legPhase: 0) }
        drawTable()
        drawPatient(awake: awake, mask: mask, incision: incision, stitches: stitches, bandage: bandage)
        drawNurse(passingTool: doctor == .operate)
        if doctor != .away {
            let (lh, rh) = hands(doctor)
            drawArm(from: NSPoint(x: docX - 4, y: shoulderY), to: lh)
            drawArm(from: NSPoint(x: docX + 4, y: shoulderY), to: rh)
            if doctor == .operate {
                stroke(Col.steel, 1.2, [rh, NSPoint(x: rh.x + 3, y: rh.y + 3)])         // scalpel
            }
            if doctor == .stitch {
                stroke(NSColor(calibratedWhite: 0.2, alpha: 0.8), 0.6, [NSPoint(x: zone.x + CGFloat(stitches) * 3 - 8, y: zone.y), rh])
            }
        }
        if !awake && doctor == .away { drawZzz() }
    }

    private func drawTable() {
        let mx = bounds.midX
        Col.steelDark.setFill()
        NSRect(x: mx - 5, y: tableTop + 4, width: 10, height: floorY - tableTop - 6).fill()
        NSBezierPath(roundedRect: NSRect(x: mx - 22, y: floorY - 3, width: 44, height: 3), xRadius: 1.5, yRadius: 1.5).fill()
        Col.steel.setFill()
        NSBezierPath(roundedRect: NSRect(x: mx - 78, y: tableTop, width: 156, height: 5), xRadius: 2, yRadius: 2).fill()
    }

    private func drawPatient(awake: Bool, mask: Bool, incision: CGFloat, stitches: Int, bandage: Bool) {
        let mx = bounds.midX
        // pillow and head
        NSColor.white.withAlphaComponent(0.9).setFill()
        NSBezierPath(roundedRect: NSRect(x: mx - 76, y: tableTop - 7, width: 18, height: 7), xRadius: 3, yRadius: 3).fill()
        let head = NSPoint(x: mx - 64, y: tableTop - 10)
        Col.skin.setFill()
        NSBezierPath(ovalIn: NSRect(x: head.x - 6, y: head.y - 6, width: 12, height: 12)).fill()
        Col.hair.setFill()
        let hair = NSBezierPath()
        hair.appendArc(withCenter: head, radius: 6.2, startAngle: 100, endAngle: 260, clockwise: false)
        hair.close(); hair.fill()
        if awake {
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: head.x - 0.5, y: head.y - 3.2, width: 1.6, height: 1.6)).fill()
            let smile = NSBezierPath()
            smile.appendArc(withCenter: NSPoint(x: head.x + 2.5, y: head.y), radius: 2.4, startAngle: -60, endAngle: 60, clockwise: false)
            smile.lineWidth = 0.9
            NSColor.black.setStroke(); smile.stroke()
        } else {
            stroke(.black, 0.8, [NSPoint(x: head.x - 0.5, y: head.y - 2.5), NSPoint(x: head.x + 1.5, y: head.y - 2.5)])
        }
        if mask {
            NSColor(calibratedRed: 0.6, green: 0.9, blue: 0.75, alpha: 0.85).setFill()
            NSBezierPath(ovalIn: NSRect(x: head.x + 1.5, y: head.y - 1.5, width: 6, height: 5)).fill()
            stroke(NSColor(calibratedRed: 0.6, green: 0.9, blue: 0.75, alpha: 0.5), 1,
                   [NSPoint(x: head.x + 7, y: head.y), NSPoint(x: head.x + 12, y: head.y - 14), NSPoint(x: mx - 100, y: dropTop + 60)])
        }
        // drape
        Col.drape.setFill()
        NSBezierPath(roundedRect: NSRect(x: mx - 57, y: drapeTop, width: 132, height: 15), xRadius: 5, yRadius: 5).fill()
        NSBezierPath(ovalIn: NSRect(x: mx + 58, y: drapeTop - 5, width: 15, height: 11)).fill()      // feet
        Col.drapeDark.setFill()
        NSRect(x: mx - 57, y: tableTop, width: 132, height: 2).fill()
        // surgical field
        let z = zone
        if bandage {
            NSColor.white.setFill()
            NSBezierPath(roundedRect: NSRect(x: z.x - 11, y: z.y - 2.5, width: 24, height: 5), xRadius: 1.5, yRadius: 1.5).fill()
            NSColor.systemRed.withAlphaComponent(0.8).setFill()
            NSRect(x: z.x - 0.5, y: z.y - 1.8, width: 2, height: 3.6).fill()
            NSRect(x: z.x - 1.3, y: z.y - 0.8, width: 3.6, height: 1.6).fill()
        } else {
            Col.skin.setFill()
            NSRect(x: z.x - 12, y: z.y - 1.5, width: 26, height: 3.5).fill()
            if incision > 0 {
                stroke(NSColor(calibratedRed: 0.75, green: 0.3, blue: 0.35, alpha: 1), 0.9,
                       [NSPoint(x: z.x - 9, y: z.y + 0.2), NSPoint(x: z.x - 9 + 18 * incision, y: z.y + 0.2)])
            }
            for i in 0..<min(stitches, 7) {
                let sx = z.x - 8 + CGFloat(i) * 2.8
                stroke(NSColor(calibratedWhite: 0.15, alpha: 1), 0.7,
                       [NSPoint(x: sx - 1, y: z.y - 1.2), NSPoint(x: sx + 1, y: z.y + 1.6)],
                       [NSPoint(x: sx + 1, y: z.y - 1.2), NSPoint(x: sx - 1, y: z.y + 1.6)])
            }
        }
    }

    private func drawZzz() {
        let base = NSPoint(x: bounds.midX - 58, y: tableTop - 20)
        for i in 0..<3 {
            let k = ((t * 0.6) + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let a = sin(k * .pi)
            text(i == 2 ? "Z" : "z", at: NSPoint(x: base.x + CGFloat(k) * 12, y: base.y - CGFloat(k) * 16),
                 size: 7 + CGFloat(k) * 4, weight: .bold, color: NSColor.white.withAlphaComponent(0.7 * a))
        }
    }

    private func drawMonitor(bpm: Int) {
        let mx = bounds.midX - 150, my = floorY - 52
        let w: CGFloat = 46, h: CGFloat = 28
        stroke(Col.steelDark, 2, [NSPoint(x: mx + w / 2, y: my + h), NSPoint(x: mx + w / 2, y: floorY - 2)])
        Col.steelDark.setFill(); NSRect(x: mx + w / 2 - 8, y: floorY - 3, width: 16, height: 3).fill()
        NSColor(calibratedWhite: 0.3, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: mx - 2, y: my - 2, width: w + 4, height: h + 4), xRadius: 3, yRadius: 3).fill()
        NSColor.black.setFill()
        NSRect(x: mx, y: my, width: w, height: h).fill()
        // scrolling ECG
        let yb = my + 17
        let path = NSBezierPath()
        for i in 0..<Int(w - 4) {
            var ph = (Double(i) - t * 28).truncatingRemainder(dividingBy: 21)
            if ph < 0 { ph += 21 }
            let dy: CGFloat = ph < 1 ? -10 : ph < 2 ? 4 : (ph > 6 && ph < 9) ? -2 : 0
            let pt = NSPoint(x: mx + 2 + CGFloat(i), y: yb + dy)
            i == 0 ? path.move(to: pt) : path.line(to: pt)
        }
        path.lineWidth = 1
        Col.ecg.setStroke(); path.stroke()
        text("♥ \(bpm)", at: NSPoint(x: mx + w - 11, y: my + 5), size: 6.5, weight: .bold, color: Col.ecg)
    }

    private func drawIV() {
        let x = bounds.midX - 96
        let top = floorY - 50
        stroke(Col.steel, 1.2, [NSPoint(x: x, y: top), NSPoint(x: x, y: floorY - 1)],
               [NSPoint(x: x - 5, y: top), NSPoint(x: x + 5, y: top)],
               [NSPoint(x: x - 5, y: floorY - 1), NSPoint(x: x + 5, y: floorY - 1)])
        NSColor(calibratedRed: 0.7, green: 0.88, blue: 1, alpha: 0.55).setFill()
        NSBezierPath(roundedRect: NSRect(x: x - 5, y: top + 2, width: 10, height: 12), xRadius: 2, yRadius: 2).fill()
        NSColor(calibratedWhite: 1, alpha: 0.3).setFill()
        NSRect(x: x - 1.5, y: top + 15, width: 3, height: 5).fill()
        let k = CGFloat((t * 1.3).truncatingRemainder(dividingBy: 1))
        NSColor(calibratedRed: 0.7, green: 0.88, blue: 1, alpha: 0.9).setFill()
        NSBezierPath(ovalIn: NSRect(x: x - 0.8, y: top + 15 + 3.5 * k, width: 1.6, height: 1.8)).fill()
        let tube = NSBezierPath()
        tube.move(to: NSPoint(x: x, y: top + 20))
        tube.curve(to: NSPoint(x: bounds.midX - 50, y: tableTop - 3),
                   controlPoint1: NSPoint(x: x + 2, y: tableTop + 6), controlPoint2: NSPoint(x: bounds.midX - 60, y: tableTop + 4))
        tube.lineWidth = 0.7
        NSColor(calibratedWhite: 1, alpha: 0.35).setStroke(); tube.stroke()
    }

    // MARK: Characters

    func drawDoctorHead(x: CGFloat, cy: CGFloat, cap: NSColor) {
        Col.skin.setFill()
        NSBezierPath(ovalIn: NSRect(x: x - 5, y: cy - 5, width: 10, height: 10)).fill()
        cap.setFill()
        let c = NSBezierPath()
        c.appendArc(withCenter: NSPoint(x: x, y: cy - 1), radius: 5.4, startAngle: 180, endAngle: 0, clockwise: false)
        c.close(); c.fill()
        NSRect(x: x - 5.6, y: cy - 1.8, width: 11.2, height: 1.4).fill()
        Col.mask.setFill()
        NSBezierPath(roundedRect: NSRect(x: x - 4.4, y: cy + 0.8, width: 8.8, height: 4), xRadius: 1.5, yRadius: 1.5).fill()
        NSColor.black.setFill()
        NSRect(x: x - 2.6, y: cy - 0.4, width: 1.3, height: 1.3).fill()
        NSRect(x: x + 1.3, y: cy - 0.4, width: 1.3, height: 1.3).fill()
    }

    func drawDoctorBody(x: CGFloat, legPhase: CGFloat, scrub: NSColor = Col.scrub, dark: NSColor = Col.scrubDark) {
        let fy = floorY
        let hip = NSPoint(x: x, y: fy - 17)
        stroke(dark, 3, [hip, NSPoint(x: x - 2.5 + 4 * legPhase, y: fy - 1.5)], [hip, NSPoint(x: x + 2.5 - 4 * legPhase, y: fy - 1.5)])
        NSColor.white.setFill()
        NSRect(x: x - 4.5 + 4 * legPhase, y: fy - 2, width: 4, height: 2).fill()
        NSRect(x: x + 0.5 - 4 * legPhase, y: fy - 2, width: 4, height: 2).fill()
        scrub.setFill()
        NSBezierPath(roundedRect: NSRect(x: x - 5.5, y: fy - 38, width: 11, height: 22), xRadius: 2.5, yRadius: 2.5).fill()
        dark.setFill()
        let v = NSBezierPath()
        v.move(to: NSPoint(x: x - 2.5, y: fy - 38)); v.line(to: NSPoint(x: x + 2.5, y: fy - 38)); v.line(to: NSPoint(x: x, y: fy - 34)); v.close()
        v.fill()
        drawDoctorHead(x: x, cy: fy - 44, cap: dark)
    }

    func drawArm(from s: NSPoint, to h: NSPoint, color: NSColor = Col.scrub) {
        stroke(color, 2.6, [s, h])
        Col.glove.setFill()
        NSBezierPath(ovalIn: NSRect(x: h.x - 1.7, y: h.y - 1.7, width: 3.4, height: 3.4)).fill()
    }

    private func drawNurse(passingTool: Bool) {
        let x = nurseX
        drawDoctorBody(x: x, legPhase: 0, scrub: Col.nurse, dark: Col.nurseDark)
        let sh = NSPoint(x: x - 3, y: shoulderY)
        let tray = NSPoint(x: x - 9, y: floorY - 27)
        // instrument tray
        Col.steel.setFill()
        NSRect(x: tray.x - 7, y: tray.y, width: 12, height: 1.8).fill()
        stroke(Col.steelDark, 0.8, [NSPoint(x: tray.x - 5, y: tray.y - 0.8), NSPoint(x: tray.x - 1, y: tray.y - 0.8)],
               [NSPoint(x: tray.x, y: tray.y - 0.8), NSPoint(x: tray.x + 4, y: tray.y - 0.8)])
        drawArm(from: NSPoint(x: x + 3, y: shoulderY), to: NSPoint(x: tray.x + 4, y: tray.y + 1), color: Col.nurse)

        // hand the doctor an instrument every 5 s
        let c = (t / 5).truncatingRemainder(dividingBy: 1)
        if passingTool && c < 0.2 {
            let k = CGFloat(c / 0.2)
            let (_, rh) = hands(.operate)
            let p = NSPoint(x: tray.x + (rh.x + 8 - tray.x) * k, y: tray.y + (rh.y - tray.y) * k - 10 * sin(.pi * k))
            drawArm(from: sh, to: p, color: Col.nurse)
            stroke(Col.steel, 1.3, [p, NSPoint(x: p.x - 4, y: p.y + 1)])
        } else {
            drawArm(from: sh, to: NSPoint(x: tray.x - 4, y: tray.y + 1), color: Col.nurse)
        }
    }

    // MARK: Break: coffee

    func drawCoffeeBreak() {
        let cx = coffeeX
        // coffee machine
        NSColor(calibratedWhite: 0.22, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: cx - 12, y: floorY - 38, width: 24, height: 38), xRadius: 3, yRadius: 3).fill()
        NSColor(calibratedWhite: 0.12, alpha: 1).setFill()
        NSRect(x: cx - 8, y: floorY - 22, width: 16, height: 14).fill()
        NSColor(calibratedRed: 0.55, green: 0.35, blue: 0.2, alpha: 1).setFill()
        NSRect(x: cx - 8, y: floorY - 34, width: 16, height: 6).fill()
        text("COFFEE", at: NSPoint(x: cx, y: floorY - 31), size: 4.5, weight: .black, color: .white)
        (sin(t * 3) > 0 ? NSColor.systemGreen : NSColor(calibratedRed: 0, green: 0.4, blue: 0, alpha: 1)).setFill()
        NSBezierPath(ovalIn: NSRect(x: cx + 6, y: floorY - 26, width: 2.5, height: 2.5)).fill()

        // doctor walks to the machine, drinks, walks back
        let p = progress
        let stand = cx - 22
        var x = stand
        var facingLeft = false
        var moving = false
        if p < 0.12 { x = docX + (stand - docX) * smooth01(p / 0.12); moving = p > 0.001 }
        else if p >= 0.88 { x = stand + (docX - stand) * smooth01((p - 0.88) / 0.12); facingLeft = true; moving = p < 0.999 }

        NSGraphicsContext.saveGraphicsState()
        if facingLeft {
            let tr = NSAffineTransform()
            tr.translateX(by: x, yBy: 0); tr.scaleX(by: -1, yBy: 1); tr.translateX(by: -x, yBy: 0); tr.concat()
        }
        let leg = moving ? CGFloat(sin(t * 11)) : 0
        drawDoctorBody(x: x, legPhase: leg * 0.6)
        let sL = NSPoint(x: x - 4, y: shoulderY), sR = NSPoint(x: x + 4, y: shoulderY)
        drawArm(from: sL, to: NSPoint(x: x - 5 - 2 * leg, y: floorY - 24))
        let cupHand: NSPoint
        if isDrinking { cupHand = cupPosition }
        else if p >= 0.88 { cupHand = NSPoint(x: x + 6, y: floorY - 29) }
        else { cupHand = NSPoint(x: x + 5 + 2 * leg, y: floorY - 24) }
        drawArm(from: sR, to: cupHand)
        if isDrinking || p >= 0.88 {
            NSColor.white.setFill()
            NSBezierPath(roundedRect: NSRect(x: cupHand.x - 1, y: cupHand.y - 5, width: 4.5, height: 5), xRadius: 1, yRadius: 1).fill()
            NSColor(calibratedRed: 0.55, green: 0.35, blue: 0.2, alpha: 1).setFill()
            NSRect(x: cupHand.x - 1, y: cupHand.y - 3, width: 4.5, height: 1).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: Heart (for the collapsed view)

    func drawHeart(center c: NSPoint, size s: CGFloat, color: NSColor) {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: c.x, y: c.y + s * 0.38))
        p.curve(to: NSPoint(x: c.x - s / 2, y: c.y - s * 0.1),
                controlPoint1: NSPoint(x: c.x - s * 0.12, y: c.y + s * 0.26), controlPoint2: NSPoint(x: c.x - s / 2, y: c.y + s * 0.12))
        p.curve(to: NSPoint(x: c.x, y: c.y - s * 0.28),
                controlPoint1: NSPoint(x: c.x - s / 2, y: c.y - s * 0.48), controlPoint2: NSPoint(x: c.x - s * 0.06, y: c.y - s * 0.46))
        p.curve(to: NSPoint(x: c.x + s / 2, y: c.y - s * 0.1),
                controlPoint1: NSPoint(x: c.x + s * 0.06, y: c.y - s * 0.46), controlPoint2: NSPoint(x: c.x + s / 2, y: c.y - s * 0.48))
        p.curve(to: NSPoint(x: c.x, y: c.y + s * 0.38),
                controlPoint1: NSPoint(x: c.x + s / 2, y: c.y + s * 0.12), controlPoint2: NSPoint(x: c.x + s * 0.12, y: c.y + s * 0.26))
        color.setFill(); p.fill()
    }
}
