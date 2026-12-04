import AppKit

/// "Road Builder" scenario: 1 minute of focus = 1 meter of road.
/// The worker digs, the excavator scoops dirt, the truck brings gravel, the roller lays asphalt.
/// On the break the worker goes to a burger place for lunch.
final class RoadScenario: Scenario {
    override var id: String { "road" }
    override var title: String { "Road Builder" }
    override var emoji: String { "🛣" }
    override var tagline: String { "1 meter of road per minute" }

    override func drawPreview(in r: NSRect) {
        let gy = r.maxY - 10
        Art.vFill(NSBezierPath(rect: r), Art.rgb(0.05, 0.07, 0.13), Art.rgb(0.15, 0.16, 0.24))
        let hills = Art.smooth([NSPoint(x: r.minX - 5, y: gy - 6), NSPoint(x: r.minX + 30, y: gy - 13), NSPoint(x: r.minX + 70, y: gy - 7),
                                NSPoint(x: r.minX + 110, y: gy - 15), NSPoint(x: r.maxX + 5, y: gy - 8)])
        hills.line(to: NSPoint(x: r.maxX + 5, y: gy)); hills.line(to: NSPoint(x: r.minX - 5, y: gy)); hills.close()
        Art.vFill(hills, Art.rgb(0.08, 0.14, 0.11), Art.rgb(0.05, 0.09, 0.07))
        let front = r.minX + r.width * 0.42
        Art.vFill(NSBezierPath(rect: NSRect(x: r.minX, y: gy, width: r.width, height: 7)), RoadColors.dirt, Art.shade(RoadColors.dirt, -0.3))
        Art.vFill(NSBezierPath(rect: NSRect(x: r.minX, y: gy, width: front - r.minX, height: 7)), Art.rgb(0.27, 0.27, 0.29), Art.rgb(0.15, 0.15, 0.17))
        for x in stride(from: r.minX + 4, to: front - 10, by: 14) {
            Art.rr(NSRect(x: x, y: gy + 3, width: 7, height: 1), 0.5).fill(with: Art.rgb(1, 0.86, 0.35, 0.9))
        }
        Art.vFill(NSBezierPath(rect: NSRect(x: r.minX, y: gy + 7, width: r.width, height: r.maxY - gy - 7)), Art.rgb(0.12, 0.25, 0.12), Art.rgb(0.05, 0.11, 0.06))
        let rx = front - 24 + 6 * CGFloat(Art.keys(t / 8, [(0, [0]), (0.45, [1]), (0.55, [1]), (0.95, [0])])[0])
        drawRoller(x: rx, y: gy + 6, turn: rx / 5, scale: 0.42)
        drawCone(x: front + 9, y: gy + 6, scale: 0.6)
        drawExcavator(origin: NSPoint(x: front + 46, y: gy + 6), t: t, scale: 0.42, working: true)
    }

    static let pxPerMeter: CGFloat = 36

    struct Project: Codable {
        var from: String
        var to: String
        var length: Double      // meters
        var built: Double = 0   // meters
        var title: String { "\(from) → \(to)" }
        var remaining: Double { max(0, length - built) }
    }

    struct Preset { let icon: String; let from: String; let to: String; let length: Double }
    let presets: [Preset] = [
        .init(icon: "🥖", from: "Home", to: "Bakery", length: 120),
        .init(icon: "🌳", from: "Home", to: "Park", length: 250),
        .init(icon: "🏞", from: "Village", to: "Lake", length: 500),
        .init(icon: "⛰", from: "Town", to: "Mountain", length: 1000),
    ]

    /// Opens the "New road…" dialog (set by AppDelegate).
    var onCustomRoute: (() -> Void)?

    // MARK: State (keys match earlier versions, so progress is kept)

    private func load<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
    private func save<T: Encodable>(_ v: T?, _ key: String) {
        if let v { defaults.set(try? JSONEncoder().encode(v), forKey: key) } else { defaults.removeObject(forKey: key) }
    }

    var project: Project? {
        get { load("road.project") }
        set { save(newValue, "road.project") }
    }
    var finished: [Project] {
        get { load("road.finished") ?? [] }
        set { save(newValue, "road.finished") }
    }
    var totalMeters: Double {
        get { defaults.double(forKey: "road.totalMeters") }
        set { defaults.set(newValue, forKey: "road.totalMeters") }
    }
    var sessionMeters: Double {
        get { defaults.double(forKey: "road.sessionMeters") }
        set { defaults.set(newValue, forKey: "road.sessionMeters") }
    }

    private var confirmChangeUntil: CFTimeInterval = 0
    var celebrateStart: CFTimeInterval = 0
    var lastWorkerCycle = -1
    var lastDigCycle = -1

    /// 1 min = 1 m (in test mode 10 s = 10 m, so movement is visible).
    func metersFor(_ seconds: TimeInterval) -> Double { seconds < 60 ? seconds : seconds / 60 }

    /// Built so far, including the running session (for animation).
    var liveBuilt: Double {
        guard let p = project else { return 0 }
        return phase == .focus ? p.built + sessionMeters * progress : p.built
    }

    func startProject(from: String, to: String, length: Double) {
        project = Project(from: from, to: to, length: max(1, length))
        NSSound(named: "Pop")?.play()
        host.setExpanded(true, pinFor: 4)
    }

    // MARK: Idle — choose a road

    override var customIdle: Bool { project == nil }

    private func presetRects() -> [(NSRect, Preset)] {
        let w: CGFloat = 132, h: CGFloat = 34, gap: CGFloat = 8
        let total = CGFloat(presets.count) * w + CGFloat(presets.count - 1) * gap
        var x = bounds.midX - total / 2
        return presets.map { pr in
            defer { x += w + gap }
            return (NSRect(x: x, y: dropTop + 34, width: w, height: h), pr)
        }
    }
    private func customRect() -> NSRect { NSRect(x: bounds.midX - 70, y: dropTop + 80, width: 140, height: 24) }

    override func drawCustomIdle(alpha: Double) {
        let white = NSColor.white.withAlphaComponent(alpha)
        let dim = NSColor.white.withAlphaComponent(alpha * 0.55)
        text("Where does your road go?", at: NSPoint(x: bounds.midX, y: dropTop + 16), size: 14, weight: .bold, color: white)
        for (r, pr) in presetRects() {
            button(r, title: "", fill: NSColor.systemOrange.withAlphaComponent(alpha * hoverMul(r, 0.25)), textColor: white)
            text("\(pr.icon) \(pr.from) → \(pr.to)", at: NSPoint(x: r.midX, y: r.midY - 7), size: 11, weight: .semibold, color: white)
            let pomos = Int((pr.length / 25).rounded(.up))
            text("\(Self.meters(pr.length)) · \(pomos) pomodoros", at: NSPoint(x: r.midX, y: r.midY + 8), size: 9, color: dim)
        }
        button(customRect(), title: "✏️ Custom road…",
               fill: NSColor.white.withAlphaComponent(alpha * hoverMul(customRect(), 0.12)), textColor: white)
    }

    override func clickCustomIdle(_ p: NSPoint) {
        for (r, pr) in presetRects() where r.contains(p) {
            startProject(from: pr.from, to: pr.to, length: pr.length)
        }
        if customRect().contains(p) { host.setExpanded(false); onCustomRoute?() }
    }

    // MARK: Idle — road chosen

    private func changeRect() -> NSRect { NSRect(x: bounds.midX - 60, y: dropTop + 94, width: 120, height: 16) }

    override func drawIdleHeader(alpha: Double) {
        guard let p = project else { return }
        text(p.title, at: NSPoint(x: bounds.midX, y: dropTop + 13), size: 14, weight: .bold, color: .white.withAlphaComponent(alpha))
        drawMiniMap(y: dropTop + 31, project: p, alpha: alpha)
        text("\(Self.meters(p.remaining)) to go · \(Self.estimate(p.remaining))", at: NSPoint(x: bounds.midX, y: dropTop + 47),
             size: 10, color: .white.withAlphaComponent(alpha * 0.55))
    }

    override func chipSubtitle(for seconds: TimeInterval) -> String {
        "+\(Self.meters(min(metersFor(seconds), project?.remaining ?? 0)))"
    }

    override func drawIdleFooter(alpha: Double) {
        let confirming = CACurrentMediaTime() < confirmChangeUntil
        text(confirming ? "Sure? Progress will be lost — click again" : "change road",
             at: NSPoint(x: changeRect().midX, y: changeRect().midY), size: 9,
             color: confirming ? .systemRed.withAlphaComponent(alpha) : .white.withAlphaComponent(alpha * hoverMul(changeRect(), 0.35)))
    }

    override func clickIdle(_ p: NSPoint) -> Bool {
        guard changeRect().contains(p) else { return false }
        let now = CACurrentMediaTime()
        if now < confirmChangeUntil { project = nil; confirmChangeUntil = 0 } else { confirmChangeUntil = now + 3 }
        return true
    }

    override func panelCollapsed() { confirmChangeUntil = 0 }

    override func barTexts() -> (left: String, right: String) {
        if let p = project { return (p.title, "\(Self.meters(liveBuilt)) / \(Self.meters(p.length))") }
        return ("roads finished: \(finished.count)", "total \(Self.meters(totalMeters))")
    }

    // MARK: Session

    override func begin(seconds: TimeInterval) {
        sessionMeters = min(metersFor(seconds), project?.remaining ?? 0)
    }

    override func notification(seconds: TimeInterval) -> (title: String, body: String) {
        guard let p = project else { return ("Session complete", "") }
        let m = sessionMeters
        if p.built + m >= p.length - 0.001 { return ("Road complete! 🎉", "\(p.title) — \(Self.meters(p.length)). Well done!") }
        return ("+\(Self.meters(m)) of road built 🛣️",
                "\(p.title): \(Self.meters(p.built + m)) / \(Self.meters(p.length)). Time for a break!")
    }

    override func restNotification() -> (title: String, body: String) {
        ("Break's over 🍔", "The worker is back from lunch — keep building!")
    }

    override func finish(silent: Bool) -> Bool {
        guard var p = project else { return false }
        p.built = min(p.length, p.built + sessionMeters)
        totalMeters += sessionMeters
        let goal = p.built >= p.length - 0.001
        if goal {
            p.built = p.length
            var f = finished; f.append(p); finished = f
            celebrateStart = CACurrentMediaTime()
        }
        project = p
        return goal
    }

    override func abandon() { sessionMeters = 0 }
    override func goalAcknowledged() { project = nil }

    override func focusSubtitle() -> String? {
        "+\(Self.meters(sessionMeters * progress)) of \(Self.meters(sessionMeters))"
    }
    override func doneTitle() -> String { "+\(Self.meters(sessionMeters)) of road built! 🛣️" }
    override func goalTitle() -> String { "\(project?.title ?? "Road") is complete! 🎉" }
    override var nextLabel: String { "🚧 Keep building" }
    override var goalNextLabel: String { "🗺 New road" }
    override var restIcon: String { "🍔" }
    override func restStatus() -> String {
        progress < 0.13 ? "worker heading to lunch 🚶" : progress < 0.87 ? "worker having lunch 🍔" : "back to work 🥤"
    }
    override func compactDoneText() -> String { "+\(Self.meters(sessionMeters))" }

    // MARK: Drawing

    override func drawScene(alpha: Double) {
        switch phase {
        case .focus: drawSite(alpha: alpha, working: true)
        case .done: drawSite(alpha: alpha, working: false)
        case .goalDone: drawSite(alpha: alpha, working: false, celebrate: true)
        case .rest: drawRestScene(alpha: alpha)
        case .idle: break
        }
    }

    override func drawCompactIcon(in r: NSRect) {
        switch phase {
        case .focus:
            drawExcavator(origin: NSPoint(x: r.midX - 10, y: r.maxY - 3), t: t, scale: 0.4, working: true)
        case .done, .goalDone:
            text("🛣", at: NSPoint(x: r.midX, y: r.midY), size: 14, color: .white)
        case .rest:
            text("🍔", at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .idle: break
        }
    }

    override func tick(dt: Double) {
        if phase == .focus { spawnSiteParticles(dt: dt) }
        if phase == .goalDone, Int(t * 10) % 3 == 0 {
            let colors: [NSColor] = [.systemPink, .systemYellow, .systemGreen, .systemBlue, .systemOrange]
            particles.add(Particle(x: .random(in: 0...bounds.width), y: dropTop, vx: .random(in: -20...20),
                                   vy: .random(in: 0...40), life: 1.6, color: colors.randomElement()!, size: 3))
        }
    }

    private func drawMiniMap(y: CGFloat, project p: Project, alpha: Double) {
        let x0: CGFloat = 70, x1 = bounds.width - 70
        let frac = CGFloat(p.built / p.length)
        let track = NSRect(x: x0, y: y - 3, width: x1 - x0, height: 6)
        RoadColors.dirt.withAlphaComponent(alpha * 0.7).setFill()
        NSBezierPath(roundedRect: track, xRadius: 3, yRadius: 3).fill()
        var done = track; done.size.width = max(6, track.width * frac)
        RoadColors.asphalt.withAlphaComponent(alpha).setFill()
        NSBezierPath(roundedRect: done, xRadius: 3, yRadius: 3).fill()
        NSColor.systemYellow.withAlphaComponent(alpha * 0.8).setFill()
        var dx = x0 + 6
        while dx < x0 + track.width * frac - 6 { NSRect(x: dx, y: y - 0.5, width: 5, height: 1).fill(); dx += 10 }
        text("A", at: NSPoint(x: x0 - 12, y: y), size: 10, weight: .heavy, color: .white.withAlphaComponent(alpha))
        text("🏁", at: NSPoint(x: x1 + 12, y: y - 1), size: 11, color: .white)
        text("\(Int(frac * 100))%", at: NSPoint(x: min(x1 - 14, max(x0 + 14, x0 + track.width * frac)), y: y - 11),
             size: 8, weight: .bold, color: .systemYellow.withAlphaComponent(alpha))
    }

    // MARK: Formatting

    static func meters(_ m: Double) -> String {
        if m >= 1000 { return String(format: "%.2f km", m / 1000) }
        if m < 10 && m != m.rounded() { return String(format: "%.1f m", m) }
        return "\(Int(m.rounded(.down))) m"
    }

    /// "≈ 3 h 20 min of focus · 8 pomodoros"
    static func estimate(_ m: Double) -> String {
        let mins = Int(m.rounded(.up))
        let h = mins / 60, mm = mins % 60
        let time = h > 0 ? (mm > 0 ? "\(h) h \(mm) min" : "\(h) h") : "\(mm) min"
        let pomos = Int((Double(mins) / 25).rounded(.up))
        return "≈ \(time) of focus · \(pomos) \(pomos == 1 ? "pomodoro" : "pomodoros")"
    }
}
