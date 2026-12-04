import AppKit

// MARK: - Formatting and math

func clock(_ s: TimeInterval) -> String {
    let t = max(0, Int(s.rounded(.up)))
    return String(format: "%d:%02d", t / 60, t % 60)
}

func durationLabel(_ s: TimeInterval) -> String {
    s < 60 ? "\(Int(s)) s" : "\(Int(s / 60)) min"
}

func easeOutBack(_ t: Double) -> Double {
    let c1 = 1.6, c3 = c1 + 1
    return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2)
}

func smooth01(_ v: Double) -> CGFloat {
    let c = max(0, min(1, v))
    return CGFloat(c * c * (3 - 2 * c))
}

/// Deterministic "random" number 0..1 for an integer (for pebbles, hues…).
func hash01(_ i: Int) -> CGFloat {
    var x = UInt64(bitPattern: Int64(i)) &* 0x9E37_79B9_7F4A_7C15
    x ^= x >> 31; x = x &* 0xBF58_476D_1CE4_E5B9; x ^= x >> 27
    return CGFloat(x % 10_000) / 10_000
}

// MARK: - Particles

struct Particle {
    var x, y, vx, vy: CGFloat
    var life: Double
    var color: NSColor
    var size: CGFloat = 2.5
    var gravity: CGFloat = 220
    var decay: Double = 1.5
    /// Soft particles (dust, smoke, steam) are drawn as fading blobs that grow over their life.
    var soft = false
    var grow: CGFloat = 0
}

final class Particles {
    private(set) var items: [Particle] = []
    var isEmpty: Bool { items.isEmpty }

    func add(_ p: Particle) { items.append(p) }
    func removeAll() { items.removeAll() }

    /// A burst of particles, mostly upward.
    func burst(at p: NSPoint, color: NSColor, count: Int, speed: ClosedRange<CGFloat> = 40...130, size: CGFloat = 3) {
        for _ in 0..<count {
            let a = CGFloat.random(in: (.pi * 1.1)...(.pi * 1.9))
            let s = CGFloat.random(in: speed)
            items.append(Particle(x: p.x, y: p.y, vx: cos(a) * s, vy: sin(a) * s, life: 1, color: color, size: size))
        }
    }

    func update(_ dt: Double, floor: CGFloat) {
        for i in items.indices {
            items[i].x += items[i].vx * dt
            items[i].y += items[i].vy * dt
            items[i].vy += items[i].gravity * dt
            items[i].life -= dt * items[i].decay
        }
        items.removeAll { $0.life <= 0 || $0.y > floor + 5 }
    }

    func draw(alpha: Double) {
        for p in items {
            let a = min(1, max(0, p.life)) * alpha * Double(p.color.alphaComponent)
            if p.soft {
                let r = p.size / 2 + p.grow * CGFloat(1 - min(1, max(0, p.life)))
                Art.glow(NSPoint(x: p.x, y: p.y), radius: r, color: p.color.withAlphaComponent(a), core: 0.25)
            } else {
                p.color.withAlphaComponent(a).setFill()
                NSBezierPath(ovalIn: NSRect(x: p.x - p.size / 2, y: p.y - p.size / 2, width: p.size, height: p.size)).fill()
            }
        }
    }
}

// MARK: - Drawing (coordinates are flipped: y grows downward)

enum Draw {
    static func text(_ s: String, at c: NSPoint, size: CGFloat, weight: NSFont.Weight = .regular,
                     color: NSColor, mono: Bool = false) {
        let font = mono ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
                        : NSFont.systemFont(ofSize: size, weight: weight)
        let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color])
        let sz = a.size()
        a.draw(at: NSPoint(x: c.x - sz.width / 2, y: c.y - sz.height / 2))
    }

    /// The largest font size up to `size` at which `s` fits in `width`.
    static func fit(_ s: String, size: CGFloat, weight: NSFont.Weight = .regular, width: CGFloat) -> CGFloat {
        let w = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).size().width
        return w <= width ? size : max(6, size * width / w)
    }

    static func stroke(_ c: NSColor, _ w: CGFloat, _ segs: [[NSPoint]]) {
        c.setStroke()
        for s in segs where !s.isEmpty {
            let p = NSBezierPath(); p.lineWidth = w; p.lineCapStyle = .round; p.lineJoinStyle = .round
            p.move(to: s[0]); for q in s.dropFirst() { p.line(to: q) }
            p.stroke()
        }
    }

    static func withAlpha(_ a: Double, _ body: () -> Void) {
        guard a < 0.999, let ctx = NSGraphicsContext.current?.cgContext else { body(); return }
        ctx.saveGState()
        ctx.setAlpha(a)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        body()
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    static func button(_ r: NSRect, title: String, fill: NSColor, textColor: NSColor, size: CGFloat = 11) {
        fill.setFill()
        let rad = min(10, r.height / 2)
        NSBezierPath(roundedRect: r, xRadius: rad, yRadius: rad).fill()
        if !title.isEmpty { text(title, at: NSPoint(x: r.midX, y: r.midY), size: size, weight: .semibold, color: textColor) }
    }

    static func progressBar(centerX: CGFloat, y: CGFloat, width w: CGFloat, value: Double, color: NSColor, alpha: Double) {
        let track = NSRect(x: centerX - w / 2, y: y, width: w, height: 5)
        NSColor.white.withAlphaComponent(0.12 * alpha).setFill()
        NSBezierPath(roundedRect: track, xRadius: 2.5, yRadius: 2.5).fill()
        color.withAlphaComponent(alpha).setFill()
        var fill = track; fill.size.width = max(5, w * CGFloat(value))
        NSBezierPath(roundedRect: fill, xRadius: 2.5, yRadius: 2.5).fill()
    }

    /// Rectangle with square top and rounded bottom corners (the "island" shape around the notch).
    static func bottomRoundedRect(_ r: NSRect, radius: CGFloat) -> NSBezierPath {
        let rad = min(radius, r.height / 2, r.width / 2)
        let p = NSBezierPath()
        p.move(to: NSPoint(x: r.minX, y: r.minY))
        p.line(to: NSPoint(x: r.maxX, y: r.minY))
        p.line(to: NSPoint(x: r.maxX, y: r.maxY - rad))
        p.curve(to: NSPoint(x: r.maxX - rad, y: r.maxY),
                controlPoint1: NSPoint(x: r.maxX, y: r.maxY), controlPoint2: NSPoint(x: r.maxX, y: r.maxY))
        p.line(to: NSPoint(x: r.minX + rad, y: r.maxY))
        p.curve(to: NSPoint(x: r.minX, y: r.maxY - rad),
                controlPoint1: NSPoint(x: r.minX, y: r.maxY), controlPoint2: NSPoint(x: r.minX, y: r.maxY))
        p.close()
        return p
    }
}
