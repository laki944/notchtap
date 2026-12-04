import AppKit

/// "Forest" scenario: every focus session is one tree. The tree grows during the session
/// and joins your forest when it is done. Species is random; size depends on duration.
final class ForestScenario: Scenario {
    override var id: String { "forest" }
    override var title: String { "Forest" }
    override var emoji: String { "🌳" }
    override var tagline: String { "1 tree per session" }

    override func drawPreview(in r: NSRect) {
        drawBackdrop(in: r, groundY: r.maxY - 6, small: true)
        let seeds = [0, 1, 4, 3, 2]
        let growing = min(1, (t * 0.3).truncatingRemainder(dividingBy: 1.3))
        for (i, s) in seeds.enumerated() {
            let cx = r.minX + r.width * (CGFloat(i) + 0.5) / CGFloat(seeds.count)
            let h: CGFloat = i == 2 ? 40 : 30 + CGFloat(i % 2) * 4
            drawTree(in: NSRect(x: cx - h * 0.3, y: r.maxY - 4 - h, width: h * 0.6, height: h),
                     progress: i == 2 ? growing : 1, seed: s, alpha: 1, ground: false, fog: i == 2 ? 0 : 0.15, detail: false)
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
        withAlpha(alpha) {
            drawBackdrop(in: bounds, groundY: fullForestArea().maxY - 14)
            drawForest(in: fullForestArea(), alpha: 1, highlightLast: false)
        }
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

    private var sceneGround: CGFloat { bounds.height - 12 }

    override func drawScene(alpha: Double) {
        withAlpha(alpha) {
            switch phase {
            case .focus:
                let gy = sceneGround
                drawBackdrop(in: bounds, groundY: gy)
                let h = gy - dropTop - 4
                let sway = CGFloat(sin(t * 0.9)) * 0.8 * CGFloat(progress)
                let box = NSRect(x: bounds.midX - h * 0.36 + sway, y: gy - h, width: h * 0.72, height: h)
                Art.glow(NSPoint(x: bounds.midX, y: gy - 2), radius: 60, color: Art.rgb(1, 0.9, 0.6, 0.10), squash: 0.25)
                drawTree(in: box, progress: progress, seed: seed, alpha: 1)
                drawGrass(groundY: gy, front: true)
            case .done, .goalDone:
                drawBackdrop(in: bounds, groundY: lowerForestArea().maxY - 14)
                drawForest(in: lowerForestArea(), alpha: 1, highlightLast: true)
            case .rest:
                drawBackdrop(in: bounds, groundY: lowerForestArea().maxY - 14)
                drawForest(in: lowerForestArea(), alpha: 1, highlightLast: false)
            case .idle: break
            }
        }
    }

    override func drawCompactIcon(in r: NSRect) {
        let s = barHeight - 6
        let icon = NSRect(x: r.midX - s * 0.36, y: 3, width: s * 0.72, height: s)
        switch phase {
        case .focus: drawTree(in: icon, progress: progress, seed: seed, alpha: 1, ground: false)
        case .done, .goalDone: drawTree(in: icon, progress: 1, seed: seed, alpha: 1, ground: false)
        case .rest: text("🍃", at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .idle: break
        }
    }

    override func tick(dt: Double) {
        // Leaves drift down during the break
        if phase == .rest, Double.random(in: 0..<1) < 0.1 {
            let (dark, light) = Species.of(Int.random(in: 0..<100_000)).leaves(Int.random(in: 0..<100))
            particles.add(Particle(x: .random(in: 20...(bounds.width - 20)), y: dropTop + 40,
                                   vx: .random(in: -15...15), vy: .random(in: 5...15), life: 1,
                                   color: Bool.random() ? dark : light, size: 2.6, gravity: 8, decay: 0.3))
        }
    }

    // MARK: Backdrop

    /// Misty dawn clearing: soft sky, light rays, layered tree lines, fireflies and a meadow.
    func drawBackdrop(in area: NSRect, groundY gy: CGFloat, small: Bool = false) {
        let top = small ? area.minY : dropTop
        let sky = NSBezierPath(rect: NSRect(x: area.minX, y: top, width: area.width, height: gy - top + 2))
        Art.vFill(sky, stops: [(Art.rgb(0, 0, 0, small ? 1 : 0), 0), (Art.rgb(0.04, 0.10, 0.11), 0.45),
                               (Art.rgb(0.12, 0.22, 0.20), 0.85), (Art.rgb(0.24, 0.30, 0.24), 1)])
        if !small {
            for i in 0..<3 {
                let x = area.maxX - 90 - CGFloat(i) * 70 + CGFloat(sin(t * 0.15 + Double(i))) * 12
                Art.beam(from: NSPoint(x: x + 60, y: top), to: NSPoint(x: x - 30, y: gy), startWidth: 16, endWidth: 46,
                         color: Art.rgb(1, 0.95, 0.75, 0.045))
            }
        }
        treeLine(area: area, base: gy - 2, height: small ? 12 : 34, color: Art.rgb(0.09, 0.16, 0.16), step: small ? 8 : 9, seed: 3)
        treeLine(area: area, base: gy, height: small ? 9 : 22, color: Art.rgb(0.05, 0.11, 0.09), step: small ? 7 : 7, seed: 11)
        Art.vFill(NSBezierPath(rect: NSRect(x: area.minX, y: gy - (small ? 8 : 22), width: area.width, height: small ? 8 : 22)),
                  Art.rgb(0.6, 0.7, 0.62, 0), Art.rgb(0.6, 0.7, 0.62, 0.12))

        let meadow = Art.smooth([NSPoint(x: area.minX - 10, y: gy + 2), NSPoint(x: area.minX + area.width * 0.3, y: gy - 1),
                                 NSPoint(x: area.midX, y: gy - 2.5), NSPoint(x: area.maxX - area.width * 0.3, y: gy - 1),
                                 NSPoint(x: area.maxX + 10, y: gy + 2)])
        meadow.line(to: NSPoint(x: area.maxX + 10, y: area.maxY + 2)); meadow.line(to: NSPoint(x: area.minX - 10, y: area.maxY + 2)); meadow.close()
        Art.vFill(meadow, Art.rgb(0.20, 0.38, 0.17), Art.rgb(0.06, 0.15, 0.07))
        if small { return }
        for i in 0..<9 {
            let fx = area.minX + hash01(i * 7) * area.width + CGFloat(sin(t * 0.5 + Double(i) * 2.1)) * 18
            let fy = gy - 8 - hash01(i * 3) * 40 + CGFloat(cos(t * 0.7 + Double(i))) * 6
            let blink = 0.5 + 0.5 * sin(t * (1.5 + Double(hash01(i)) * 2) + Double(i))
            Art.glow(NSPoint(x: fx, y: fy), radius: 5, color: Art.rgb(0.85, 1, 0.5, 0.35 * blink))
            Art.oval(NSPoint(x: fx, y: fy), 0.7).fill(with: Art.rgb(0.95, 1, 0.7, 0.4 + 0.6 * blink))
        }
    }

    private func treeLine(area: NSRect, base: CGFloat, height: CGFloat, color: NSColor, step: CGFloat, seed: Int) {
        let path = NSBezierPath()
        var x = area.minX - step
        var i = 0
        while x < area.maxX + step {
            let h = height * (0.35 + 0.65 * hash01(i * 13 + seed))
            if hash01(i * 7 + seed) > 0.45 {
                path.append(Art.roundedPoly([NSPoint(x: x - h * 0.3, y: base), NSPoint(x: x, y: base - h), NSPoint(x: x + h * 0.3, y: base)],
                                            radius: 1.5))
            } else {
                path.append(Art.oval(NSPoint(x: x, y: base - h * 0.5), h * 0.36, h * 0.5))
                path.append(NSBezierPath(rect: NSRect(x: x - 0.8, y: base - h * 0.2, width: 1.6, height: h * 0.2)))
            }
            x += step * (0.7 + 0.6 * hash01(i * 3 + seed)); i += 1
        }
        path.append(NSBezierPath(rect: NSRect(x: area.minX - step, y: base - 2, width: area.width + 2 * step, height: 4)))
        Art.vFill(path, Art.shade(color, 0.12), Art.shade(color, -0.2))
    }

    /// Swaying grass blades and little flowers along the bottom edge.
    func drawGrass(groundY gy: CGFloat, front: Bool) {
        let n = Int(bounds.width / 3.5)
        for i in 0..<n {
            let x = CGFloat(i) * 3.5 + hash01(i) * 3
            let h = 3 + hash01(i * 7) * 6
            let lean = (hash01(i * 3) - 0.5) * 3 + CGFloat(sin(t * 1.6 + Double(x) * 0.04)) * 1.2
            let base = gy + 4 + hash01(i * 5) * 6
            Art.line(Art.shade(Art.rgb(0.24, 0.46, 0.2), Double(hash01(i * 11)) * 0.4 - 0.25), 1, NSPoint(x: x, y: base),
                     NSPoint(x: x + lean, y: base - h))
            if hash01(i * 19) > 0.93 {
                let c = hash01(i * 23) > 0.5 ? Art.rgb(1, 0.95, 0.9) : Art.rgb(1, 0.85, 0.3)
                Art.oval(NSPoint(x: x + lean, y: base - h), 0.9).fill(with: c.withAlphaComponent(0.85))
            }
        }
    }

    // MARK: Forest

    /// Two rows (back row smaller and hazier), newest trees on the right.
    private func forestSlots(in area: NSRect, trees: [Tree]) -> [(tree: Tree, rect: NSRect, front: Bool, isLast: Bool)] {
        let slot: CGFloat = 24
        let perRow = max(1, Int((area.width - slot / 2) / slot))
        let shown = Array(trees.suffix(perRow * 2))
        let maxH = area.height - 4
        return shown.enumerated().map { k, tr in
            let front = k % 2 == 0
            let col = CGFloat(k / 2)
            let cx = area.minX + col * slot + (front ? slot / 2 : slot) + (hash01(tr.seed) - 0.5) * 5
            let baseline = front ? area.maxY - 3 : area.maxY - 14
            let scale = CGFloat(0.6 + 0.4 * min(1, tr.minutes / 45)) * (front ? 1 : 0.8)
            let h = min(50 * scale, maxH), w = h * 0.66
            return (tr, NSRect(x: cx - w / 2, y: baseline - h, width: w, height: h), front, k == shown.count - 1)
        }
    }

    private func drawForest(in area: NSRect, alpha: Double, highlightLast: Bool) {
        let trees = forest
        if trees.isEmpty {
            text("your forest is empty — plant your first tree 🌱", at: NSPoint(x: area.midX, y: area.midY - 6), size: 12,
                 weight: .medium, color: .white.withAlphaComponent(alpha * 0.7))
            drawGrass(groundY: area.maxY - 10, front: true)
            return
        }
        let slots = forestSlots(in: area, trees: trees)
        for s in slots.filter({ !$0.front }) + slots.filter({ $0.front }) {
            var r = s.rect
            if highlightLast && s.isLast {
                let k = CGFloat(max(0, easeOutBack(min(1, (CACurrentMediaTime() - popStart) / 0.6))))
                r = NSRect(x: r.midX - r.width * k / 2, y: r.maxY - r.height * k, width: r.width * k, height: r.height * k)
                Art.glow(NSPoint(x: s.rect.midX, y: s.rect.maxY - 2), radius: 22, color: Art.rgb(1, 0.9, 0.4, 0.35), squash: 0.3)
            }
            Art.groundShadow(x: r.midX + 1, y: r.maxY, width: r.width * 0.9, alpha: 0.45)
            drawTree(in: r, progress: 1, seed: s.tree.seed, alpha: 1, ground: false, fog: s.front ? 0 : 0.35, detail: false)
        }
        drawGrass(groundY: area.maxY - 8, front: true)
        if trees.count > slots.count {
            text("+\(trees.count - slots.count) older", at: NSPoint(x: area.minX + 34, y: area.minY + 6), size: 9,
                 color: .white.withAlphaComponent(alpha * 0.5))
        }
    }

    // MARK: Tree

    /// Draws one tree growing from a seed (progress 0) to full size (1) inside `r`, standing on its bottom edge.
    /// `fog` blends it toward the mist for trees further back; `detail` adds leaf texture.
    func drawTree(in r: NSRect, progress p: Double, seed: Int, alpha: Double, ground: Bool = true,
                  fog: Double = 0, detail: Bool = true) {
        withAlpha(alpha) { treeBody(r, p: p, seed: seed, ground: ground, fog: fog, detail: detail) }
    }

    private func treeBody(_ r: NSRect, p: Double, seed: Int, ground: Bool, fog: Double, detail: Bool) {
        let sp = Species.of(seed)
        let mist = Art.rgb(0.16, 0.25, 0.22)
        var (dark, light) = sp.leaves(seed)
        dark = Art.mix(Art.shade(dark, -0.15), mist, fog)
        light = Art.mix(light, mist, fog)
        let bark = Art.mix(Art.rgb(0.45, 0.30, 0.18), mist, fog)
        let H = r.height, W = r.width
        let base = NSPoint(x: r.midX, y: r.maxY - (ground ? H * 0.03 : 0))
        func rnd(_ k: Int) -> CGFloat { hash01(seed &* 31 &+ k) }

        if ground {
            let mound = Art.oval(NSPoint(x: base.x, y: base.y + 1), W * 0.3, max(2, H * 0.035))
            Art.vFill(mound, Art.rgb(0.42, 0.29, 0.17), Art.rgb(0.22, 0.14, 0.08))
        }
        if p < 0.05 {
            let s = max(2, W * 0.05)
            let nut = Art.oval(NSPoint(x: base.x, y: base.y - s * 0.4), s, s * 0.7)
            Art.vFill(nut, Art.rgb(0.68, 0.48, 0.26), Art.rgb(0.4, 0.26, 0.12))
            Art.oval(NSPoint(x: base.x - s * 0.3, y: base.y - s * 0.7), s * 0.3, s * 0.18).fill(with: NSColor.white.withAlphaComponent(0.35))
            return
        }
        let leafGreen = Art.mix(Art.rgb(0.35, 0.72, 0.30), mist, fog)
        if p < 0.2 {
            let k = CGFloat(Art.ease((p - 0.05) / 0.15))
            let h = H * (0.05 + 0.17 * k)
            let sw = CGFloat(sin(t * 1.8)) * h * 0.06
            let tip = NSPoint(x: base.x + sw, y: base.y - h)
            let stem = Art.smooth([base, NSPoint(x: base.x + h * 0.08, y: base.y - h * 0.5), tip])
            stem.lineWidth = max(1, W * 0.025); stem.lineCapStyle = .round
            leafGreen.setStroke(); stem.stroke()
            for (ang, sz) in [(-2.5, 1.0), (-0.65, 0.9)] as [(Double, CGFloat)] {
                let len = max(2.5, W * 0.13 * k * sz)
                Art.at(tip, rotate: CGFloat(ang + sin(t * 2) * 0.08)) { leafShape(len: len, color: leafGreen) }
            }
            return
        }

        let g = CGFloat(Art.ease((p - 0.2) / 0.8))
        let sway = CGFloat(sin(t * 0.9 + Double(seed % 7))) * H * 0.012 * g
        if sp == .pine { pineBody(base: base, W: W, H: H, g: g, sway: sway, dark: dark, light: light, bark: bark, detail: detail, rnd: rnd); return }

        let trunkH = H * (0.14 + 0.16 * g)
        let crownR = min(W * (0.22 + 0.40 * g), H * 0.36)
        let lean = (rnd(1) - 0.5) * W * 0.1
        let top = NSPoint(x: base.x + lean + sway, y: base.y - trunkH)
        let crownC = NSPoint(x: top.x, y: top.y - crownR * 0.62)
        let tw = max(1.4, W * (0.04 + 0.05 * g))

        // trunk with root flare and branches reaching into the crown
        Art.oval(NSPoint(x: base.x, y: base.y - tw * 0.2), tw * 0.95, tw * 0.35).fill(with: Art.shade(bark, -0.2))
        let trunk = Art.taper(base, top, tw, tw * 0.5, bulge: lean * 0.25)
        Art.hFill(trunk, Art.shade(bark, 0.2), Art.shade(bark, -0.35))
        for i in 0..<3 {
            let from = NSPoint(x: Art.lerp(base.x, top.x, 0.7 + 0.1 * Double(i)), y: Art.lerp(base.y, top.y, 0.7 + 0.1 * Double(i)))
            let to = NSPoint(x: crownC.x + (CGFloat(i) - 1) * crownR * 0.4, y: crownC.y - crownR * (0.1 + 0.3 * rnd(40 + i)))
            Art.taper(from, to, tw * 0.55, tw * 0.15).fill(with: Art.shade(bark, -0.1))
        }

        // canopy: overlapping leaf clusters, lit from the upper left
        let n = detail ? 13 : 9
        var blobs: [(NSPoint, CGFloat)] = [(crownC, crownR * 0.6)]
        for i in 0..<n {
            let a = Double(i) / Double(n) * 2 * .pi + Double(rnd(10 + i)) * 0.6
            let d = 0.45 + 0.55 * rnd(20 + i)
            let br = crownR * (0.34 + 0.18 * rnd(30 + i))
            let bs = CGFloat(sin(t * 1.3 + Double(i) + Double(seed % 5))) * crownR * 0.025 * g
            blobs.append((NSPoint(x: crownC.x + CGFloat(cos(a)) * crownR * 0.66 * d + bs,
                                  y: crownC.y + CGFloat(sin(a)) * crownR * 0.6 * d), br))
        }
        let shadow = NSBezierPath(), body = NSBezierPath(), glossy = NSBezierPath()
        for (c, br) in blobs {
            shadow.append(Art.oval(NSPoint(x: c.x + br * 0.12, y: c.y + br * 0.16), br))
            body.append(Art.oval(c, br))
            if c.y < crownC.y + crownR * 0.1 {
                glossy.append(Art.oval(NSPoint(x: c.x - br * 0.22, y: c.y - br * 0.25), br * 0.6))
            }
        }
        shadow.fill(with: Art.shade(dark, -0.35))
        Art.vFill(body, Art.shade(light, 0.05), dark)
        glossy.fill(with: Art.shade(light, 0.2).withAlphaComponent(0.45))

        if detail && crownR > 8 {
            for i in 0..<34 {
                let a = Double(rnd(60 + i)) * 2 * .pi
                let d = sqrt(rnd(100 + i))
                let pt = NSPoint(x: crownC.x + CGFloat(cos(a)) * crownR * 0.85 * d, y: crownC.y + CGFloat(sin(a)) * crownR * 0.72 * d)
                let upper = pt.y < crownC.y
                (upper ? Art.shade(light, 0.25) : Art.shade(dark, -0.2)).withAlphaComponent(0.55).setFill()
                Art.oval(pt, max(0.6, crownR * 0.07), max(0.45, crownR * 0.05)).fill()
            }
        }

        // species accents once the tree is grown
        let bloom = max(0, (g - 0.7) / 0.3)
        guard bloom > 0 else { return }
        let count = detail ? 9 : 5
        for i in 0..<count {
            let a = Double(rnd(200 + i)) * 2 * .pi
            let d = 0.25 + 0.6 * rnd(220 + i)
            let pt = NSPoint(x: crownC.x + CGFloat(cos(a)) * crownR * 0.8 * d, y: crownC.y + CGFloat(sin(a)) * crownR * 0.65 * d)
            let rr = max(0.7, crownR * 0.075) * bloom
            switch sp {
            case .cherry:
                Art.oval(pt, rr * 1.3).fill(with: Art.mix(Art.rgb(1, 0.92, 0.95), mist, fog))
                Art.oval(pt, rr * 0.45).fill(with: Art.rgb(0.95, 0.45, 0.6))
            case .oak:
                Art.oval(pt, rr).fill(with: Art.mix(Art.rgb(0.85, 0.2, 0.15), mist, fog))
                Art.oval(NSPoint(x: pt.x - rr * 0.3, y: pt.y - rr * 0.3), rr * 0.35).fill(with: NSColor.white.withAlphaComponent(0.5))
            case .autumn:
                Art.oval(pt, rr * 1.2, rr * 0.8).fill(with: Art.mix(Art.rgb(0.75, 0.15, 0.08), mist, fog))
            case .pine: break
            }
        }
    }

    private func pineBody(base: NSPoint, W: CGFloat, H: CGFloat, g: CGFloat, sway: CGFloat,
                          dark: NSColor, light: NSColor, bark: NSColor, detail: Bool, rnd: (Int) -> CGFloat) {
        let trunkH = H * (0.08 + 0.08 * g)
        let tw = max(1.4, W * (0.04 + 0.04 * g))
        let total = H * (0.3 + 0.66 * g)
        let halfW = W * (0.17 + 0.31 * g)
        Art.hFill(Art.taper(base, NSPoint(x: base.x + sway * 0.3, y: base.y - trunkH - 4), tw, tw * 0.6),
                  Art.shade(bark, 0.15), Art.shade(bark, -0.35))
        let tiers = 5
        let bottom = base.y - trunkH
        let tierH = (total - trunkH) / CGFloat(tiers) * 1.55
        for i in 0..<tiers {
            let k = CGFloat(i) / CGFloat(tiers)
            let yBot = bottom - (total - trunkH) * k * 0.86
            let yTop = yBot - tierH
            let w = halfW * (1 - k * 0.72)
            let cx = base.x + sway * (0.4 + k)
            let droop = tierH * 0.12
            let tier = Art.roundedPoly([
                NSPoint(x: cx + sway * 0.3, y: yTop),
                NSPoint(x: cx + w * 0.45, y: yTop + tierH * 0.55),
                NSPoint(x: cx + w, y: yBot + droop),
                NSPoint(x: cx + w * 0.55, y: yBot - droop * 0.4),
                NSPoint(x: cx + w * 0.2, y: yBot + droop * 0.6),
                NSPoint(x: cx - w * 0.2, y: yBot + droop * 0.6),
                NSPoint(x: cx - w * 0.55, y: yBot - droop * 0.4),
                NSPoint(x: cx - w, y: yBot + droop),
                NSPoint(x: cx - w * 0.45, y: yTop + tierH * 0.55),
            ], radius: max(0.8, w * 0.12))
            Art.vFill(tier, Art.shade(dark, 0), Art.shade(dark, -0.3))
            Art.clipped(tier) {
                Art.hFill(NSBezierPath(rect: NSRect(x: cx - w, y: yTop, width: w * 1.1, height: tierH * 1.3)),
                          Art.shade(light, 0.05).withAlphaComponent(0.85), light.withAlphaComponent(0))
                if detail && w > 6 {
                    for j in 0..<7 {
                        let nx = cx - w * 0.8 + rnd(300 + i * 10 + j) * w * 1.6
                        let ny = yTop + tierH * (0.45 + 0.45 * rnd(400 + i * 10 + j))
                        Art.line(Art.shade(light, 0.2).withAlphaComponent(0.4), 0.6, NSPoint(x: nx, y: ny), NSPoint(x: nx - 1.5, y: ny + 1.8))
                    }
                }
            }
        }
    }

    private func leafShape(len: CGFloat, color: NSColor) {
        let leaf = Art.smooth([NSPoint(x: 0, y: 0), NSPoint(x: len * 0.5, y: -len * 0.28), NSPoint(x: len, y: 0),
                               NSPoint(x: len * 0.5, y: len * 0.22)], closed: true, tension: 0.9)
        Art.vFill(leaf, Art.shade(color, 0.2), Art.shade(color, -0.25))
        Art.line(Art.shade(color, -0.3).withAlphaComponent(0.6), 0.4, NSPoint(x: len * 0.1, y: 0), NSPoint(x: len * 0.85, y: 0))
    }
}
