import AppKit

/// "Forest" scenario: every focus session is one tree. The tree grows during the session
/// and joins your forest when it is done. Species is random; size depends on duration.
final class ForestScenario: Scenario {
    override var id: String { "forest" }
    override var title: String { "Forest" }
    override var emoji: String { "🌳" }
    override var tagline: String { "Grow a forest — 1 tree per session" }

    override func drawPreview(in r: NSRect) {
        NSColor(calibratedRed: 0.1, green: 0.25, blue: 0.12, alpha: 0.7).setFill()
        NSRect(x: r.minX, y: r.maxY - 6, width: r.width, height: 6).fill()
        let seeds = [0, 1, 4, 3, 2]
        let growing = min(1, (t * 0.3).truncatingRemainder(dividingBy: 1.3))
        for (i, s) in seeds.enumerated() {
            let cx = r.minX + r.width * (CGFloat(i) + 0.5) / CGFloat(seeds.count)
            let h: CGFloat = i == 2 ? 40 : 30 + CGFloat(i % 2) * 4
            drawTree(in: NSRect(x: cx - h * 0.3, y: r.maxY - 5 - h, width: h * 0.6, height: h),
                     progress: i == 2 ? growing : 1, seed: s, alpha: 1, ground: false)
        }
    }

    struct Tree: Codable {
        var date: Double        // when it was added to the forest
        var minutes: Double     // focus length
        var seed: Int           // picks species and hue
    }

    enum Species: Int, CaseIterable {
        case oak, pine, autumn, cherry

        static func of(_ seed: Int) -> Species { Species(rawValue: abs(seed) % 4)! }

        var name: String {
            switch self {
            case .oak: return "oak"
            case .pine: return "pine"
            case .autumn: return "maple"
            case .cherry: return "cherry tree"
            }
        }

        /// (dark leaf, light leaf), with a small per-seed hue variation
        func leaves(_ seed: Int) -> (NSColor, NSColor) {
            let j = CGFloat((abs(seed) / 4) % 7) / 7 * 0.14 - 0.07
            func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
                NSColor(calibratedRed: max(0, min(1, r + j)), green: max(0, min(1, g + j)), blue: max(0, min(1, b)), alpha: 1)
            }
            switch self {
            case .oak: return (c(0.13, 0.50, 0.22), c(0.30, 0.75, 0.32))
            case .pine: return (c(0.06, 0.36, 0.22), c(0.12, 0.52, 0.30))
            case .autumn: return (c(0.80, 0.33, 0.10), c(0.97, 0.62, 0.15))
            case .cherry: return (c(0.88, 0.48, 0.62), c(0.98, 0.72, 0.82))
            }
        }
    }

    // MARK: State

    var forest: [Tree] {
        get { defaults.data(forKey: "forest").flatMap { try? JSONDecoder().decode([Tree].self, from: $0) } ?? [] }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "forest") }
    }
    var seed: Int {
        get { defaults.integer(forKey: "seed") }
        set { defaults.set(newValue, forKey: "seed") }
    }
    var sessionMinutes: Double {
        get { defaults.double(forKey: "forest.minutes") }
        set { defaults.set(newValue, forKey: "forest.minutes") }
    }
    var today: Int { forest.filter { Calendar.current.isDateInToday(Date(timeIntervalSince1970: $0.date)) }.count }
    var species: Species { Species.of(seed) }

    private var showForest = false
    private var popStart: CFTimeInterval = 0

    // MARK: Idle

    private func galleryRect() -> NSRect { NSRect(x: bounds.midX - 75, y: dropTop + 93, width: 150, height: 17) }
    private func backRect() -> NSRect { NSRect(x: bounds.midX - 50, y: bounds.height - 22, width: 100, height: 18) }
    private func fullForestArea() -> NSRect { NSRect(x: 14, y: dropTop + 4, width: bounds.width - 28, height: bounds.height - dropTop - 30) }
    private func lowerForestArea() -> NSRect { NSRect(x: 14, y: dropTop + 46, width: bounds.width - 28, height: bounds.height - dropTop - 50) }

    override var customIdle: Bool { showForest }

    override func drawIdleHeader(alpha: Double) {
        text("Plant a tree — how long will you focus?", at: NSPoint(x: bounds.midX, y: dropTop + 18), size: 14, weight: .bold,
             color: .white.withAlphaComponent(alpha))
        text("today \(today) 🌳 · \(forest.count) in your forest", at: NSPoint(x: bounds.midX, y: dropTop + 40), size: 10,
             color: .white.withAlphaComponent(alpha * 0.55))
    }

    override func chipSubtitle(for seconds: TimeInterval) -> String {
        seconds < 600 ? "🌱 small" : seconds < 1500 ? "🌿 medium" : "🌳 large"
    }

    override func drawIdleFooter(alpha: Double) {
        let r = galleryRect()
        button(r, title: "🌲 My forest · \(forest.count)", fill: .white.withAlphaComponent(alpha * hoverMul(r, 0.1)),
               textColor: .white.withAlphaComponent(alpha * 0.75), size: 10)
    }

    override func clickIdle(_ p: NSPoint) -> Bool {
        guard galleryRect().contains(p) else { return false }
        showForest = true
        return true
    }

    override func drawCustomIdle(alpha: Double) {
        drawForest(in: fullForestArea(), alpha: alpha, highlightLast: false)
        let r = backRect()
        button(r, title: "← back", fill: .white.withAlphaComponent(alpha * hoverMul(r, 0.12)),
               textColor: .white.withAlphaComponent(alpha), size: 10)
    }

    override func clickCustomIdle(_ p: NSPoint) {
        if backRect().contains(p) { showForest = false }
    }

    override func panelCollapsed() { showForest = false }

    override func barTexts() -> (left: String, right: String) { ("today \(today) 🌳", "forest \(forest.count)") }

    // MARK: Session

    override func begin(seconds: TimeInterval) {
        seed = Int.random(in: 0..<100_000)
        sessionMinutes = seconds / 60
    }

    override func notification(seconds: TimeInterval) -> (title: String, body: String) {
        ("Your tree has grown 🌳", "\(durationLabel(seconds)) of focus — a new \(species.name) joined your forest. Time for a break!")
    }
    override func restNotification() -> (title: String, body: String) { ("Break's over 🍃", "Ready to plant another tree?") }

    override func finish(silent: Bool) -> Bool {
        var f = forest
        f.append(Tree(date: Date().timeIntervalSince1970, minutes: sessionMinutes, seed: seed))
        forest = f
        popStart = CACurrentMediaTime()
        if !silent, let last = forestSlots(in: lowerForestArea(), trees: f).last {
            particles.burst(at: NSPoint(x: last.rect.midX, y: last.rect.midY), color: species.leaves(seed).1, count: 20)
        }
        return false
    }

    override func focusSubtitle() -> String? { "growing: \(species.name)" }
    override func doneTitle() -> String { "A new \(species.name) has grown! 🌲" }
    override var nextLabel: String { "🌱 New tree" }
    override var restIcon: String { "🍃" }
    override func restStatus() -> String { "the forest is resting" }

    // MARK: Drawing

    override func drawScene(alpha: Double) {
        switch phase {
        case .focus:
            let gy = bounds.height - 10
            NSColor(calibratedRed: 0.1, green: 0.25, blue: 0.12, alpha: 0.5 * alpha).setFill()
            NSBezierPath(roundedRect: NSRect(x: bounds.midX - 140, y: gy - 6, width: 280, height: 12), xRadius: 6, yRadius: 6).fill()
            let sway = CGFloat(sin(t * 1.4)) * 1.2 * CGFloat(progress)
            let box = NSRect(x: bounds.midX - 45 + sway, y: dropTop + 2, width: 90, height: gy - dropTop - 2)
            drawTree(in: box, progress: progress, seed: seed, alpha: alpha)
        case .done, .goalDone:
            drawForest(in: lowerForestArea(), alpha: alpha, highlightLast: true)
        case .rest:
            drawForest(in: lowerForestArea(), alpha: alpha * 0.8, highlightLast: false)
        case .idle: break
        }
    }

    override func drawCompactIcon(in r: NSRect) {
        let s = barHeight - 6
        let icon = NSRect(x: r.midX - s / 2, y: 3, width: s, height: s)
        switch phase {
        case .focus: drawTree(in: icon, progress: progress, seed: seed, alpha: 1)
        case .done, .goalDone: drawTree(in: icon, progress: 1, seed: seed, alpha: 1)
        case .rest: text("🍃", at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .idle: break
        }
    }

    override func tick(dt: Double) {
        // Leaves slowly fall during the break
        if phase == .rest, Double.random(in: 0..<1) < 0.08 {
            let (dark, light) = Species.of(Int.random(in: 0..<100_000)).leaves(Int.random(in: 0..<100))
            particles.add(Particle(x: .random(in: 20...(bounds.width - 20)), y: dropTop + 40,
                                   vx: .random(in: -15...15), vy: .random(in: 5...15), life: 1,
                                   color: Bool.random() ? dark : light, size: 3, gravity: 8, decay: 0.35))
        }
    }

    // MARK: Forest

    /// Two rows (back row smaller and darker), newest trees on the right.
    private func forestSlots(in area: NSRect, trees: [Tree]) -> [(tree: Tree, rect: NSRect, front: Bool, isLast: Bool)] {
        let slot: CGFloat = 24
        let perRow = max(1, Int((area.width - slot / 2) / slot))
        let shown = Array(trees.suffix(perRow * 2))
        let maxH = area.height - 4
        return shown.enumerated().map { k, tr in
            let front = k % 2 == 0
            let col = CGFloat(k / 2)
            let cx = area.minX + col * slot + (front ? slot / 2 : slot)
            let baseline = front ? area.maxY - 2 : area.maxY - 14
            let scale = CGFloat(0.6 + 0.4 * min(1, tr.minutes / 45)) * (front ? 1 : 0.8)
            let h = min(46 * scale, maxH), w = h * 28 / 46
            return (tr, NSRect(x: cx - w / 2, y: baseline - h, width: w, height: h), front, k == shown.count - 1)
        }
    }

    private func drawForest(in area: NSRect, alpha: Double, highlightLast: Bool) {
        let trees = forest
        let ground = NSRect(x: area.minX, y: area.maxY - 20, width: area.width, height: 22)
        NSColor(calibratedRed: 0.1, green: 0.25, blue: 0.12, alpha: 0.45 * alpha).setFill()
        NSBezierPath(roundedRect: ground, xRadius: 10, yRadius: 10).fill()

        if trees.isEmpty {
            text("your forest is empty — plant your first tree 🌱", at: NSPoint(x: area.midX, y: area.midY - 6), size: 12,
                 weight: .medium, color: .white.withAlphaComponent(alpha * 0.6))
            return
        }
        let slots = forestSlots(in: area, trees: trees)
        for s in slots.filter({ !$0.front }) + slots.filter({ $0.front }) {
            var r = s.rect
            var a = alpha * (s.front ? 1 : 0.7)
            if highlightLast && s.isLast {
                let k = CGFloat(max(0, easeOutBack(min(1, (CACurrentMediaTime() - popStart) / 0.6))))
                r = NSRect(x: r.midX - r.width * k / 2, y: r.maxY - r.height * k, width: r.width * k, height: r.height * k)
                a = alpha
                NSColor.systemYellow.withAlphaComponent(0.25 * alpha).setFill()
                NSBezierPath(ovalIn: NSRect(x: s.rect.midX - 12, y: s.rect.maxY - 5, width: 24, height: 8)).fill()
            }
            drawTree(in: r, progress: 1, seed: s.tree.seed, alpha: a, ground: false)
        }
        if trees.count > slots.count {
            text("+\(trees.count - slots.count) older", at: NSPoint(x: area.minX + 34, y: area.minY + 6), size: 9,
                 color: .white.withAlphaComponent(alpha * 0.45))
        }
    }

    // MARK: Tree

    func drawTree(in r: NSRect, progress p: Double, seed: Int, alpha: Double, ground: Bool = true) {
        func ss(_ a: Double, _ b: Double) -> CGFloat { smooth01((p - a) / (b - a)) }
        let sp = Species.of(seed)
        let (dark0, light0) = sp.leaves(seed)
        let dark = dark0.withAlphaComponent(alpha), light = light0.withAlphaComponent(alpha)
        let groundY = r.maxY - r.height * (ground ? 0.06 : 0)
        let cx = r.midX

        if ground {
            NSColor(calibratedRed: 0.36, green: 0.24, blue: 0.14, alpha: alpha).setFill()
            NSBezierPath(ovalIn: NSRect(x: cx - r.width * 0.32, y: groundY - r.height * 0.05,
                                        width: r.width * 0.64, height: r.height * 0.1)).fill()
        }
        if p < 0.06 {   // seed
            NSColor(calibratedRed: 0.55, green: 0.38, blue: 0.2, alpha: alpha).setFill()
            NSBezierPath(ovalIn: NSRect(x: cx - r.width * 0.05, y: groundY - r.height * 0.07,
                                        width: r.width * 0.1, height: r.height * 0.07)).fill()
            return
        }

        // Trunk
        let trunkFrac: CGFloat = sp == .pine ? 0.22 : 0.36
        let trunkH = r.height * (0.12 + trunkFrac * ss(0.05, 0.7))
        let trunkW = max(1.5, r.width * (0.03 + 0.06 * ss(0.1, 1)))
        let topY = groundY - trunkH
        NSColor(calibratedRed: 0.45, green: 0.3, blue: 0.18, alpha: alpha).setFill()
        NSBezierPath(roundedRect: NSRect(x: cx - trunkW / 2, y: topY, width: trunkW, height: trunkH),
                     xRadius: trunkW / 2, yRadius: trunkW / 2).fill()

        let cr = r.width * (0.1 + 0.2 * ss(0.08, 1))

        if sp == .pine {
            let layers: [(CGFloat, CGFloat, NSColor)] = [(1.5, 0.35, dark), (1.2, -0.45, light), (0.85, -1.2, dark)]
            for (wMul, yOff, c) in layers {
                let baseY = topY + yOff * cr + cr * 0.6
                let half = cr * wMul
                let path = NSBezierPath()
                path.move(to: NSPoint(x: cx - half, y: baseY))
                path.line(to: NSPoint(x: cx + half, y: baseY))
                path.line(to: NSPoint(x: cx, y: baseY - cr * 1.35))
                path.close()
                c.setFill(); path.fill()
            }
            return
        }

        let blobs: [(CGFloat, CGFloat, CGFloat, NSColor)] = [
            (-0.75, 0.15, 0.85, dark), (0.75, 0.15, 0.85, dark),
            (0, -0.55, 1.0, dark), (-0.35, -0.1, 0.9, light), (0.4, -0.25, 0.8, light),
        ]
        for (dx, dy, s, c) in blobs {
            c.setFill()
            let rr = cr * s
            NSBezierPath(ovalIn: NSRect(x: cx + dx * cr - rr, y: topY + dy * cr - rr, width: 2 * rr, height: 2 * rr)).fill()
        }
        if p >= 1 {
            let dot: NSColor
            switch sp {
            case .oak: dot = .systemRed
            case .autumn: dot = NSColor(calibratedRed: 0.6, green: 0.15, blue: 0.05, alpha: 1)
            case .cherry: dot = .white
            case .pine: dot = .clear
            }
            dot.withAlphaComponent(alpha).setFill()
            for (dx, dy) in [(-0.6, 0.0), (0.5, -0.4), (0.1, 0.2), (-0.2, -0.7)] as [(CGFloat, CGFloat)] {
                let fr = max(1, cr * 0.13)
                NSBezierPath(ovalIn: NSRect(x: cx + dx * cr - fr, y: topY + dy * cr - fr, width: 2 * fr, height: 2 * fr)).fill()
            }
        }
    }
}
