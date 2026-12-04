import AppKit

/// The NotchTap logo, drawn with the same toolkit as the scenes.
/// `.build/debug/NotchTap --logo <dir>` writes AppIcon.png (1024×1024) and the DMG window background.
enum Logo {
    private static func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

    /// Draws the icon into a 1024×1024 flipped canvas.
    static func draw(_ phase: Double = 0.72) {
        let s = NSRect(x: 100, y: 100, width: 824, height: 824)
        let squircle = Art.rr(s, 185)

        // drop shadow under the tile
        Art.glow(P(512, 900), radius: 420, color: NSColor.black.withAlphaComponent(0.35), squash: 0.18)

        // sky: night above, sunset glow toward the horizon
        Art.vFill(squircle, stops: [(Art.rgb(0.10, 0.09, 0.24), 0), (Art.rgb(0.33, 0.15, 0.42), 0.55),
                                    (Art.rgb(0.98, 0.45, 0.32), 0.82), (Art.rgb(1, 0.70, 0.40), 1)])
        Art.clipped(squircle) {
            for i in 0..<46 {
                let x = 110 + hash01(i * 3 + 1) * 804, y = 110 + hash01(i * 3 + 2) * 380
                let r = 1.5 + hash01(i * 3 + 3) * 3.5
                Art.glow(P(x, y), radius: r * 3, color: NSColor.white.withAlphaComponent(0.25))
                Art.oval(P(x, y), r).fill(with: NSColor.white.withAlphaComponent(0.55 + 0.4 * Double(hash01(i * 3 + 3))))
            }
            Art.glow(P(512, 830), radius: 420, color: Art.rgb(1, 0.75, 0.45, 0.55), squash: 0.35)

            // hills, far to near
            func hill(_ base: CGFloat, _ amp: CGFloat, _ seed: Int, _ top: NSColor, _ bottom: NSColor) {
                var pts: [NSPoint] = [P(60, 980)]
                for k in 0...8 {
                    let x = 60 + CGFloat(k) * 113
                    pts.append(P(x, base - amp * (0.5 + 0.5 * sin(CGFloat(k) * 0.9 + CGFloat(seed)))))
                }
                pts.append(P(964, 980))
                let path = Art.smooth(pts, closed: true, tension: 0.8)
                Art.vFill(path, top, bottom)
            }
            hill(760, 60, 1, Art.rgb(0.42, 0.20, 0.42), Art.rgb(0.28, 0.12, 0.30))
            hill(820, 50, 4, Art.rgb(0.22, 0.12, 0.28), Art.rgb(0.14, 0.07, 0.18))

            // a road winding to the horizon
            let road = NSBezierPath()
            road.move(to: P(470, 935)); road.curve(to: P(505, 800), controlPoint1: P(480, 880), controlPoint2: P(560, 840))
            road.line(to: P(515, 800)); road.curve(to: P(620, 935), controlPoint1: P(590, 845), controlPoint2: P(560, 880))
            road.close()
            Art.vFill(road, Art.rgb(0.18, 0.16, 0.22), Art.rgb(0.10, 0.09, 0.13))
            let dash = Art.smooth([P(511, 805), P(540, 845), P(540, 890), P(545, 935)])
            dash.lineWidth = 6; dash.setLineDash([22, 18], count: 2, phase: 0)
            Art.rgb(1, 0.85, 0.4, 0.85).setStroke(); dash.stroke()

            // trees on the near hill
            for (x, h) in [(250.0, 90.0), (300.0, 120.0), (720.0, 110.0), (780.0, 80.0)] as [(CGFloat, CGFloat)] {
                let baseY: CGFloat = 840
                let tree = Art.roundedPoly([P(x, baseY - h), P(x + h * 0.32, baseY), P(x - h * 0.32, baseY)], radius: 8)
                Art.vFill(tree, Art.rgb(0.20, 0.32, 0.30), Art.rgb(0.08, 0.14, 0.14))
            }

            // the notch, dropped open into a panel
            let panel = NSBezierPath()
            let l: CGFloat = 250, r: CGFloat = 774, bottom: CGFloat = 590, rad: CGFloat = 110, flare: CGFloat = 34
            panel.move(to: P(l - flare, 100))
            panel.curve(to: P(l, 100 + flare), controlPoint1: P(l - flare * 0.2, 100), controlPoint2: P(l, 100 + flare * 0.2))
            panel.line(to: P(l, bottom - rad))
            panel.curve(to: P(l + rad, bottom), controlPoint1: P(l, bottom - rad * 0.45), controlPoint2: P(l + rad * 0.45, bottom))
            panel.line(to: P(r - rad, bottom))
            panel.curve(to: P(r, bottom - rad), controlPoint1: P(r - rad * 0.45, bottom), controlPoint2: P(r, bottom - rad * 0.45))
            panel.line(to: P(r, 100 + flare))
            panel.curve(to: P(r + flare, 100), controlPoint1: P(r, 100 + flare * 0.2), controlPoint2: P(r + flare * 0.2, 100))
            panel.close()
            Art.glow(P(512, 560), radius: 330, color: NSColor.black.withAlphaComponent(0.45), squash: 0.35)
            Art.vFill(panel, Art.rgb(0.02, 0.02, 0.03), Art.rgb(0.06, 0.06, 0.08))

            // focus ring
            let c = P(512, 360), rr: CGFloat = 148, w: CGFloat = 40
            let track = Art.oval(c, rr); track.lineWidth = w
            NSColor.white.withAlphaComponent(0.09).setStroke(); track.stroke()
            let start: CGFloat = -90, end = start + 360 * CGFloat(phase)
            Art.glow(c, radius: rr + 70, color: Art.rgb(1, 0.5, 0.3, 0.18), core: 0.6)
            let n = 120
            for i in 0..<n {
                let a0 = start + (end - start) * CGFloat(i) / CGFloat(n)
                let a1 = start + (end - start) * CGFloat(i + 1) / CGFloat(n) + 0.6
                let seg = NSBezierPath()
                seg.appendArc(withCenter: c, radius: rr, startAngle: a0, endAngle: a1)
                seg.lineWidth = w; seg.lineCapStyle = i == 0 ? .round : .butt
                Art.mix(Art.rgb(1, 0.72, 0.25), Art.rgb(1, 0.30, 0.45), Double(i) / Double(n)).setStroke()
                seg.stroke()
            }
            let ha = end * .pi / 180
            let head = P(c.x + rr * cos(ha), c.y + rr * sin(ha))
            Art.glow(head, radius: 70, color: Art.rgb(1, 0.4, 0.5, 0.6))
            Art.oval(head, w / 2).fill(with: Art.rgb(1, 0.34, 0.47))
            Art.oval(head, w * 0.28).fill(with: .white)

            // tap: a soft play-dot in the middle
            Art.glow(c, radius: 90, color: Art.rgb(1, 0.6, 0.4, 0.25))
            let tri = Art.roundedPoly([P(c.x - 34, c.y - 50), P(c.x + 56, c.y), P(c.x - 34, c.y + 50)], radius: 14)
            Art.vFill(tri, Art.rgb(1, 0.96, 0.9), Art.rgb(1, 0.78, 0.62))
        }
        // rim light
        let rim = Art.rr(s.insetBy(dx: 2, dy: 2), 183); rim.lineWidth = 4
        NSColor.white.withAlphaComponent(0.14).setStroke(); rim.stroke()
        Art.gloss(squircle, strength: 0.07)
    }

    static func render(size: NSSize, scale: CGFloat = 1, _ body: @escaping () -> Void) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        let cg = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
        // flip so y grows downward, like the rest of the app (text included)
        cg.translateBy(x: 0, y: size.height)
        cg.scaleBy(x: 1, y: -1)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
        body()
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    /// DMG window background (660×400 pt, written at 1x and 2x): "drag to Applications".
    static func drawDMGBackground() {
        let w: CGFloat = 660, h: CGFloat = 400
        Art.vFill(NSBezierPath(rect: NSRect(x: 0, y: 0, width: w, height: h)), stops: [
            (Art.rgb(0.10, 0.09, 0.22), 0), (Art.rgb(0.24, 0.12, 0.34), 0.7), (Art.rgb(0.45, 0.20, 0.36), 1)])
        for i in 0..<60 {
            let x = hash01(i * 3 + 7) * w, y = hash01(i * 3 + 8) * h * 0.8
            Art.oval(P(x, y), 0.6 + hash01(i * 3 + 9) * 1.2).fill(with: NSColor.white.withAlphaComponent(0.35))
        }
        Art.glow(P(w / 2, h + 40), radius: 340, color: Art.rgb(1, 0.55, 0.35, 0.35), squash: 0.4)
        Draw.text("NotchTap", at: P(w / 2, 58), size: 30, weight: .heavy, color: .white)
        Draw.text("Focus sessions that live in your notch", at: P(w / 2, 92), size: 13, weight: .medium,
                  color: NSColor.white.withAlphaComponent(0.7))
        // arrow from the app (x 180) to Applications (x 480), icons sit at y 220
        let arrow = Art.smooth([P(258, 222), P(330, 205), P(402, 222)])
        arrow.lineWidth = 5; arrow.lineCapStyle = .round
        arrow.setLineDash([2, 12], count: 2, phase: 0)
        NSColor.white.withAlphaComponent(0.75).setStroke(); arrow.stroke()
        Art.roundedPoly([P(398, 210), P(416, 224), P(396, 234)], radius: 2).fill(with: NSColor.white.withAlphaComponent(0.85))
        Draw.text("Drag NotchTap into Applications", at: P(w / 2, 330), size: 13, weight: .semibold,
                  color: NSColor.white.withAlphaComponent(0.85))
        Draw.text("Blocked on first launch? System Settings → Privacy & Security → Open Anyway", at: P(w / 2, 352), size: 11,
                  color: NSColor.white.withAlphaComponent(0.55))
    }

    static func write(dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let icon = render(size: NSSize(width: 1024, height: 1024)) { draw() }
        Snapshot.write(icon, to: "\(dir)/AppIcon.png")
        let bg1 = render(size: NSSize(width: 660, height: 400)) { drawDMGBackground() }
        Snapshot.write(bg1, to: "\(dir)/dmg-background.png")
        let bg2 = render(size: NSSize(width: 660, height: 400), scale: 2) { drawDMGBackground() }
        Snapshot.write(bg2, to: "\(dir)/dmg-background@2x.png")
    }
}
