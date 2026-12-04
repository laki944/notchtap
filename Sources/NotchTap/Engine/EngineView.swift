import AppKit

/// Panel around the notch: open animation, mouse tracking, timer, phases and shared UI.
/// The scene and the session "reward" come from the current `Scenario`.
final class EngineView: NSView {
    static let wing: CGFloat = 70           // "wings" left/right of the notch when collapsed
    static let sideWidth: CGFloat = 200     // how far the panel extends left/right when open
    static let dropHeight: CGFloat = 112    // how far it drops below the menu bar
    static let hoverDelay: Double = 0.6       // how long the mouse must rest on the notch to open it

    let store = EngineStore()
    let scenarios: [Scenario]
    private(set) var scenario: Scenario
    let particles = Particles()
    let testMode = CommandLine.arguments.contains("--test")

    var notchWidth: CGFloat = 200
    var barHeight: CGFloat = 32
    var hasNotch = true
    var onExpandChange: ((Bool) -> Void)?
    var onScenarioChange: (() -> Void)?
    /// Builds the app menu (scenarios, Quit, …) shown from the ⋯ button or a right-click.
    var makeMenu: (() -> NSMenu)?

    private(set) var expanded = false
    private(set) var sceneT: Double = 0
    private(set) var hoverPoint: NSPoint?
    private var pinnedUntil: CFTimeInterval = 0
    private var hoverTime = 0.0
    /// Wings tucked away while the mouse is on other menu bar items, so they aren't covered.
    private var wingsTucked = false
    private var wingsReturnAt: CFTimeInterval = 0
    private var outsideTime = 0.0
    private var confirmUntil: CFTimeInterval = 0
    private var showPicker = false
    private var curW: CGFloat = 0
    private var curH: CGFloat = 0
    private var lastTick = CACurrentMediaTime()
    private var lastSecond = -1

    var choices: [TimeInterval] { (testMode ? [10] : []) + [5, 10, 15, 25, 45].map { TimeInterval($0 * 60) } }
    var restDuration: TimeInterval { testMode ? 30 : 5 * 60 }

    init(scenarios: [Scenario]) {
        self.scenarios = scenarios
        let saved = UserDefaults.standard.string(forKey: "engine.scenario")
        scenario = scenarios.first { $0.id == saved } ?? scenarios[0]
        super.init(frame: .zero)
        scenarios.forEach { $0.host = self }
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    var remaining: TimeInterval { store.endDate.map { $0.timeIntervalSinceNow } ?? 0 }
    var progress: Double {
        let d = store.duration
        return d > 0 ? min(1, max(0, 1 - remaining / d)) : 0
    }
    private var compactVisible: Bool { store.phase != .idle }
    var canSwitchScenario: Bool { store.phase == .idle }

    // MARK: Startup

    func start() {
        curW = notchWidth; curH = barHeight
        if let end = store.endDate, end <= Date() { finishTimer(silent: true) }
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    func setExpanded(_ v: Bool, pinFor seconds: Double = 0) {
        if seconds > 0 { pinnedUntil = CACurrentMediaTime() + seconds }
        guard v != expanded else { return }
        expanded = v
        hoverTime = 0; outsideTime = 0
        if !v { confirmUntil = 0; showPicker = false; scenario.panelCollapsed() }
        // First run: offer the scenario picker right away
        if v && store.scenarioID == nil && store.phase == .idle && scenarios.count > 1 { showPicker = true }
        onExpandChange?(v)
    }

    func selectScenario(_ id: String) {
        guard canSwitchScenario, let s = scenarios.first(where: { $0.id == id }) else { return }
        store.scenarioID = id
        showPicker = false
        guard s !== scenario else { return }
        scenario.panelCollapsed()
        scenario = s
        particles.removeAll()
        onScenarioChange?()
    }

    /// Open the scenario picker (from the menu or the button next to the notch).
    func openPicker() {
        guard canSwitchScenario else { return }
        showPicker = true
        setExpanded(true, pinFor: 4)
    }

    // MARK: Snapshots (offscreen rendering for development, see App/Snapshot.swift)

    func snapshotSetup(phase: Phase, progress: Double, duration: TimeInterval) {
        store.phase = phase
        store.duration = duration
        store.endDate = phase == .focus || phase == .rest ? Date().addingTimeInterval(duration * (1 - progress)) : nil
        expanded = true
        showPicker = false
        curW = bounds.width; curH = bounds.height
    }

    /// The panel as it looks fully open, rendered at 2x. Draws offscreen,
    /// so it needs no Screen Recording permission.
    func capturePanel() -> NSBitmapImageRep? {
        let saved = (expanded, curW, curH)
        expanded = true; curW = bounds.width; curH = bounds.height
        defer { expanded = saved.0; curW = saved.1; curH = saved.2; needsDisplay = true }
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * 2), pixelsHigh: Int(bounds.height * 2),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = bounds.size
        cacheDisplay(in: bounds, to: rep)
        return rep
    }

    /// Snapshot helpers: show the collapsed bar, or the scenario picker.
    func snapshotCollapsed() {
        expanded = false
        curW = notchWidth + (compactVisible ? 2 * Self.wing : 0); curH = barHeight
    }
    func snapshotPicker() {
        store.phase = .idle
        expanded = true
        showPicker = true
        curW = bounds.width; curH = bounds.height
    }

    func snapshotAdvance(_ dt: Double) {
        sceneT += dt
        scenario.tick(dt: dt)
        particles.update(dt, floor: bounds.height)
    }

    // MARK: Actions

    private func startSession(_ seconds: TimeInterval) {
        store.duration = seconds
        store.endDate = Date().addingTimeInterval(seconds)
        scenario.begin(seconds: seconds)
        store.phase = .focus
        let n = scenario.notification(seconds: seconds)
        Notifier.schedule(after: seconds, title: n.title, body: n.body)
        NSSound(named: "Submarine")?.play()
    }

    private func startRest() {
        store.duration = restDuration
        store.endDate = Date().addingTimeInterval(restDuration)
        store.phase = .rest
        let n = scenario.restNotification()
        Notifier.schedule(after: restDuration, title: n.title, body: n.body)
        NSSound(named: "Pop")?.play()
    }

    private func cancelTimer(abandoned: Bool) {
        Notifier.cancel()
        if abandoned { scenario.abandon() }
        store.endDate = nil
        store.phase = .idle
        NSSound(named: abandoned ? "Funk" : "Pop")?.play()
    }

    private func finishTimer(silent: Bool = false) {
        let was = store.phase
        store.endDate = nil
        if was == .focus {
            let goal = scenario.finish(silent: silent)
            store.phase = goal ? .goalDone : .done
            if !silent { NSSound(named: goal ? "Hero" : "Glass")?.play() }
        } else {
            store.phase = .idle
            if !silent { NSSound(named: "Hero")?.play() }
        }
        if !silent { setExpanded(true, pinFor: 6) }
    }

    // MARK: Loop

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = min(now - lastTick, 0.05)
        lastTick = now
        sceneT += dt

        if (store.phase == .focus || store.phase == .rest), store.endDate != nil, remaining <= 0 { finishTimer() }

        trackMouse(dt, now: now)

        let targetW: CGFloat, targetH: CGFloat
        if expanded { targetW = bounds.width; targetH = bounds.height }
        else if compactVisible && !wingsTucked { targetW = notchWidth + 2 * Self.wing; targetH = barHeight }
        else { targetW = notchWidth; targetH = barHeight }
        let k = CGFloat(1 - exp(-dt * 13))
        let animating = abs(targetW - curW) > 0.3 || abs(targetH - curH) > 0.3
        curW += (targetW - curW) * k
        curH += (targetH - curH) * k

        if expanded { scenario.tick(dt: dt) }
        particles.update(dt, floor: bounds.height)

        let sec = Int(Date().timeIntervalSince1970)
        let compactAnim = !expanded && store.phase == .focus
        if animating || !particles.isEmpty || expanded || compactAnim || hoverTime > 0 || sec != lastSecond {
            lastSecond = sec
            needsDisplay = true
        }
    }

    private func trackMouse(_ dt: Double, now: CFTimeInterval) {
        guard let wf = window?.frame else { return }
        let m = NSEvent.mouseLocation
        if !expanded {
            // Only the notch itself opens the panel. Anywhere else in the menu bar (the wings included)
            // tucks the wings away, so other apps' menu bar items underneath stay visible and clickable.
            let notchHot = NSRect(x: wf.midX - notchWidth / 2, y: wf.maxY - barHeight, width: notchWidth, height: barHeight)
                .insetBy(dx: -4, dy: -4)
            let screen = window?.screen?.frame ?? wf
            let inMenuBar = m.y >= screen.maxY - barHeight - 1 && m.x >= screen.minX && m.x <= screen.maxX
            if inMenuBar && !notchHot.contains(m) {
                wingsTucked = true
                wingsReturnAt = now + 0.8
            } else if notchHot.contains(m) || now > wingsReturnAt {
                wingsTucked = false
            }
            let hot = notchHot
            if hot.contains(m) {
                hoverTime += dt
                if hoverTime >= Self.hoverDelay { setExpanded(true) }
            } else {
                hoverTime = max(0, hoverTime - dt * 4)   // the ring drains quickly when the mouse leaves
            }
        } else {
            if wf.insetBy(dx: -10, dy: -10).contains(m) || now < pinnedUntil {
                outsideTime = 0
            } else {
                outsideTime += dt
                if outsideTime > 0.45 { setExpanded(false) }
            }
        }
    }

    override func mouseMoved(with event: NSEvent) { hoverPoint = convert(event.locationInWindow, from: nil) }
    override func mouseExited(with event: NSEvent) { hoverPoint = nil }

    // MARK: Layout

    private var dropTop: CGFloat { barHeight }

    private func chipRects() -> [(NSRect, TimeInterval)] {
        let cs = choices
        let cw: CGFloat = 70, ch: CGFloat = 28, gap: CGFloat = 8
        let total = CGFloat(cs.count) * cw + CGFloat(cs.count - 1) * gap
        var x = bounds.midX - total / 2
        return cs.map { s in
            defer { x += cw + gap }
            return (NSRect(x: x, y: dropTop + 62, width: cw, height: ch), s)
        }
    }
    private func switchRect() -> NSRect {
        NSRect(x: bounds.midX - notchWidth / 2 - 190, y: 3, width: 180, height: barHeight - 6)
    }
    private func menuRect() -> NSRect { NSRect(x: bounds.width - 36, y: 4, width: 26, height: barHeight - 8) }
    private func pickerCloseRect() -> NSRect { NSRect(x: bounds.width - 34, y: dropTop + 2, width: 22, height: 18) }
    private func cardRects() -> [(NSRect, Scenario)] {
        let n = CGFloat(scenarios.count)
        let gap: CGFloat = 10
        let w = min(170, (bounds.width - 32 - gap * (n - 1)) / n)
        let h: CGFloat = 84
        var x = bounds.midX - (w * n + gap * (n - 1)) / 2
        return scenarios.map { s in
            defer { x += w + gap }
            return (NSRect(x: x, y: dropTop + 24, width: w, height: h), s)
        }
    }
    private func topRightRect() -> NSRect { NSRect(x: bounds.width - 104, y: dropTop + 6, width: 90, height: 22) }
    private func pairRects() -> (NSRect, NSRect) {
        let y = dropTop + 30
        return (NSRect(x: bounds.midX - 128, y: y, width: 124, height: 24),
                NSRect(x: bounds.midX + 4, y: y, width: 124, height: 24))
    }

    // MARK: Clicks

    override func mouseDown(with event: NSEvent) {
        guard expanded, curH > bounds.height - 4 else { return }
        let p = convert(event.locationInWindow, from: nil)
        pinnedUntil = 0
        let now = CACurrentMediaTime()
        let m = menuRect()
        if m.contains(p) { showMenu(at: NSPoint(x: m.maxX - 2, y: m.maxY + 4)); return }

        switch store.phase {
        case .idle:
            if scenarios.count > 1, switchRect().contains(p) { showPicker.toggle(); return }
            if showPicker {
                if pickerCloseRect().contains(p) { showPicker = false; return }
                for (r, s) in cardRects() where r.contains(p) { selectScenario(s.id); return }
                return
            }
            if scenario.customIdle { scenario.clickCustomIdle(p); return }
            for (r, secs) in chipRects() where r.contains(p) { startSession(secs); return }
            _ = scenario.clickIdle(p)
        case .focus:
            if topRightRect().contains(p) {
                if now < confirmUntil { confirmUntil = 0; cancelTimer(abandoned: true) }
                else { confirmUntil = now + 3 }
            }
        case .done:
            let (a, b) = pairRects()
            if a.contains(p) { startRest() }
            if b.contains(p) { store.phase = .idle }
        case .goalDone:
            let (a, b) = pairRects()
            if a.contains(p) { scenario.goalAcknowledged(); startRest() }
            if b.contains(p) { scenario.goalAcknowledged(); store.phase = .idle }
        case .rest:
            if topRightRect().contains(p) { cancelTimer(abandoned: false) }
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        guard expanded else { return }
        showMenu(at: convert(event.locationInWindow, from: nil))
    }

    /// The menu bar icon can end up hidden behind the notch when the menu bar is full,
    /// so the same menu is always reachable from the panel itself.
    private func showMenu(at p: NSPoint) {
        guard let menu = makeMenu?() else { return }
        pinnedUntil = .greatestFiniteMagnitude          // keep the panel open while the menu is up
        menu.popUp(positioning: nil, at: p, in: self)
        pinnedUntil = CACurrentMediaTime() + 1
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        let fullH = bounds.height
        let e = max(0, min(1, (curH - barHeight) / (fullH - barHeight)))
        let w = min(curW, bounds.width)
        let rect = NSRect(x: (bounds.width - w) / 2, y: 0, width: w, height: curH)
        let shape = Draw.bottomRoundedRect(rect, radius: 8 + 14 * e)

        let idleCollapsed = !expanded && !compactVisible && curW - notchWidth < 1
        if hasNotch || !idleCollapsed {
            NSColor.black.setFill()
            shape.fill()
        }

        NSGraphicsContext.saveGraphicsState()
        shape.addClip()

        let compactAlpha = Double(max(0, min(1, (curW - notchWidth) / (2 * Self.wing)))) * (1 - Double(e) * 3)
        if compactAlpha > 0.01 && compactVisible { drawCompact(alpha: max(0, compactAlpha)) }

        let a = max(0, (Double(e) - 0.7) / 0.3)
        if a > 0 { drawExpanded(alpha: a) }

        NSGraphicsContext.restoreGraphicsState()

        if !expanded && hoverTime > 0 { drawHoverRing(around: rect, k: min(1, hoverTime / Self.hoverDelay)) }
    }

    /// Ring around the notch that fills while the mouse rests on it: starts at the top corners,
    /// runs down the sides and meets in the middle of the bottom edge when full.
    private func drawHoverRing(around shape: NSRect, k: Double) {
        let r = shape.insetBy(dx: -1.5, dy: 0).offsetBy(dx: 0, dy: 0)
        let maxY = r.maxY + 1.5
        let rad: CGFloat = 9
        let half = r.width / 2
        let length = (maxY - rad) + rad * .pi / 2 + (half - rad)

        func halfPath(left: Bool) -> NSBezierPath {
            let x0 = left ? r.minX : r.maxX
            let dir: CGFloat = left ? 1 : -1
            let p = NSBezierPath()
            p.move(to: NSPoint(x: x0, y: 0))
            p.line(to: NSPoint(x: x0, y: maxY - rad))
            p.curve(to: NSPoint(x: x0 + dir * rad, y: maxY),
                    controlPoint1: NSPoint(x: x0, y: maxY), controlPoint2: NSPoint(x: x0, y: maxY))
            p.line(to: NSPoint(x: r.midX, y: maxY))
            p.lineCapStyle = .round
            p.setLineDash([length * CGFloat(k), length * 2], count: 2, phase: 0)
            return p
        }

        let color = NSColor.white.blended(withFraction: CGFloat(k), of: .systemOrange) ?? .white
        for left in [true, false] {
            let glow = halfPath(left: left)
            glow.lineWidth = 5
            color.withAlphaComponent(0.18 * k + 0.05).setStroke()
            glow.stroke()
            let line = halfPath(left: left)
            line.lineWidth = 2
            color.withAlphaComponent(0.55 + 0.45 * k).setStroke()
            line.stroke()
        }
    }

    private func drawCompact(alpha: Double) {
        let wingRect = NSRect(x: bounds.midX - notchWidth / 2 - Self.wing, y: 0, width: Self.wing, height: barHeight)
        let rightX = bounds.midX + notchWidth / 2 + Self.wing / 2
        Draw.withAlpha(alpha) { scenario.drawCompactIcon(in: wingRect) }
        let c = NSPoint(x: rightX, y: barHeight / 2)
        switch store.phase {
        case .focus:
            Draw.text(clock(remaining), at: c, size: 12, weight: .semibold,
                      color: NSColor.white.withAlphaComponent(alpha), mono: true)
        case .done, .goalDone:
            Draw.text(scenario.compactDoneText(), at: c, size: 12, weight: .bold,
                      color: NSColor.systemGreen.withAlphaComponent(alpha))
        case .rest:
            Draw.text(clock(remaining), at: c, size: 12, weight: .semibold,
                      color: NSColor.systemTeal.withAlphaComponent(alpha), mono: true)
        case .idle: break
        }
    }

    /// Soft dark backdrop that keeps titles and buttons readable over a busy scene.
    private func drawScrim(center: NSPoint, width: CGFloat, alpha: Double) {
        Art.glow(center, radius: width / 2, color: NSColor.black.withAlphaComponent(0.7 * alpha), squash: 0.22, core: 0.45)
    }

    /// Scenario picker: cards with a live preview, title and short tagline.
    private func drawPicker(alpha: Double) {
        let white = NSColor.white.withAlphaComponent(alpha)
        Draw.text("Choose your scenario", at: NSPoint(x: bounds.midX, y: dropTop + 11), size: 13, weight: .bold, color: white)
        let close = pickerCloseRect()
        let closeHot = hoverPoint.map { close.contains($0) } ?? false
        Draw.text("✕", at: NSPoint(x: close.midX, y: close.midY), size: 12, weight: .semibold,
                  color: NSColor.white.withAlphaComponent(alpha * (closeHot ? 1 : 0.5)))

        for (r, s) in cardRects() {
            let active = s === scenario
            let hot = hoverPoint.map { r.contains($0) } ?? false
            let card = NSBezierPath(roundedRect: r, xRadius: 10, yRadius: 10)
            NSColor.white.withAlphaComponent(alpha * (hot ? 0.13 : 0.06)).setFill()
            card.fill()
            if active || hot {
                card.lineWidth = active ? 1.8 : 1
                (active ? NSColor.systemOrange : NSColor.white).withAlphaComponent(alpha * (active ? 0.95 : 0.3)).setStroke()
                card.stroke()
            }

            // live scenario preview
            let preview = NSRect(x: r.minX + 6, y: r.minY + 6, width: r.width - 12, height: 44)
            NSGraphicsContext.saveGraphicsState()
            let clip = NSBezierPath(roundedRect: preview, xRadius: 6, yRadius: 6)
            NSColor(calibratedWhite: 0.09, alpha: alpha).setFill()
            clip.fill()
            clip.addClip()
            Draw.withAlpha(alpha) { s.drawPreview(in: preview) }
            NSGraphicsContext.restoreGraphicsState()

            let title = "\(s.emoji)  \(s.title)"
            Draw.text(title, at: NSPoint(x: r.midX, y: r.minY + 60),
                      size: Draw.fit(title, size: 11.5, weight: .semibold, width: r.width - 8), weight: .semibold, color: white)
            Draw.text(s.tagline, at: NSPoint(x: r.midX, y: r.minY + 74), size: Draw.fit(s.tagline, size: 8.5, width: r.width - 8),
                      color: NSColor.white.withAlphaComponent(alpha * 0.55))

            if active {
                let badge = NSRect(x: r.maxX - 50, y: r.minY + 9, width: 42, height: 13)
                Draw.button(badge, title: "", fill: NSColor.systemOrange.withAlphaComponent(alpha), textColor: white)
                Draw.text("ACTIVE", at: NSPoint(x: badge.midX, y: badge.midY), size: 7, weight: .heavy, color: .black)
            }
        }
    }

    private func drawExpanded(alpha: Double) {
        let white = NSColor.white.withAlphaComponent(alpha)
        let dim = NSColor.white.withAlphaComponent(alpha * 0.55)
        let leftX = bounds.midX - notchWidth / 2 - 100
        let rightX = bounds.midX + notchWidth / 2 + 100
        let now = CACurrentMediaTime()
        let bar = scenario.barTexts()

        // Menu bar strip
        if store.phase == .idle && scenarios.count > 1 {
            let r = switchRect()
            let hot = hoverPoint.map { r.contains($0) } ?? false
            Draw.button(r, title: "", fill: (showPicker ? NSColor.systemOrange : NSColor.white)
                            .withAlphaComponent(alpha * (showPicker ? 0.35 : hot ? 0.2 : 0.1)), textColor: white)
            Draw.text("\(scenario.emoji)  \(scenario.title)  \(showPicker ? "▴" : "▾")", at: NSPoint(x: r.midX, y: r.midY),
                      size: 11, weight: .semibold, color: white)
        } else {
            Draw.text(bar.left, at: NSPoint(x: leftX, y: barHeight / 2), size: 11, weight: .semibold, color: dim)
        }
        if !(store.phase == .idle && showPicker) {
            Draw.text(bar.right, at: NSPoint(x: rightX, y: barHeight / 2), size: 11, weight: .semibold, color: dim, mono: true)
        }

        let mr = menuRect()
        let menuHot = hoverPoint.map { mr.contains($0) } ?? false
        Draw.button(mr, title: "", fill: NSColor.white.withAlphaComponent(alpha * (menuHot ? 0.22 : 0.1)), textColor: white)
        Draw.text("•••", at: NSPoint(x: mr.midX, y: mr.midY), size: 8, weight: .bold, color: white)

        if store.phase == .idle && showPicker {
            drawPicker(alpha: alpha)
            particles.draw(alpha: alpha)
            return
        }

        switch store.phase {
        case .idle where scenario.customIdle:
            scenario.drawCustomIdle(alpha: alpha)

        case .idle:
            scenario.drawIdleHeader(alpha: alpha)
            for (r, secs) in chipRects() {
                let hover = hoverPoint.map { r.contains($0) } ?? false
                Draw.button(r, title: "", fill: NSColor.systemOrange.withAlphaComponent(alpha * (hover ? 0.55 : 0.28)), textColor: white)
                let sub = scenario.chipSubtitle(for: secs)
                Draw.text(durationLabel(secs), at: NSPoint(x: r.midX, y: r.midY - (sub.isEmpty ? 0 : 6)),
                          size: 11, weight: .semibold, color: white)
                if !sub.isEmpty {
                    Draw.text(sub, at: NSPoint(x: r.midX, y: r.midY + 7), size: 9, weight: .medium,
                              color: NSColor.systemYellow.withAlphaComponent(alpha * 0.9))
                }
            }
            scenario.drawIdleFooter(alpha: alpha)

        case .focus:
            scenario.drawScene(alpha: alpha)
            Draw.text(clock(remaining), at: NSPoint(x: 62, y: dropTop + 16), size: 20, weight: .bold, color: white, mono: true)
            if let sub = scenario.focusSubtitle() {
                Draw.text(sub, at: NSPoint(x: 62, y: dropTop + 34), size: 9, weight: .medium,
                          color: NSColor.systemYellow.withAlphaComponent(alpha * 0.9), mono: true)
            }
            let confirming = now < confirmUntil
            let r = topRightRect()
            Draw.button(r, title: confirming ? "Sure?" : "Give up",
                        fill: NSColor.systemRed.withAlphaComponent(alpha * (confirming ? 0.6 : (hoverPoint.map { r.contains($0) } ?? false ? 0.44 : 0.22))),
                        textColor: white)

        case .done, .goalDone:
            scenario.drawScene(alpha: alpha)
            drawScrim(center: NSPoint(x: bounds.midX, y: dropTop + 38), width: 330, alpha: alpha)
            let goal = store.phase == .goalDone
            Draw.text(goal ? scenario.goalTitle() : scenario.doneTitle(), at: NSPoint(x: bounds.midX, y: dropTop + 14),
                      size: 15, weight: .bold, color: white)
            let (a, b) = pairRects()
            let restLabel = "\(scenario.restIcon) Break \(durationLabel(restDuration))"
            Draw.button(a, title: restLabel,
                        fill: NSColor.systemTeal.withAlphaComponent(alpha * (hoverPoint.map { a.contains($0) } ?? false ? 0.85 : 0.6)),
                        textColor: white)
            Draw.button(b, title: goal ? scenario.goalNextLabel : scenario.nextLabel,
                        fill: NSColor.systemOrange.withAlphaComponent(alpha * (hoverPoint.map { b.contains($0) } ?? false ? 0.85 : 0.6)),
                        textColor: white)

        case .rest:
            scenario.drawScene(alpha: alpha)
            drawScrim(center: NSPoint(x: bounds.midX - 40, y: dropTop + 24), width: 300, alpha: alpha)
            Draw.text("Break · \(scenario.restStatus())", at: NSPoint(x: bounds.midX - 40, y: dropTop + 14),
                      size: 13, weight: .bold, color: white)
            Draw.text(clock(remaining), at: NSPoint(x: bounds.midX - 40, y: dropTop + 34), size: 20, weight: .bold,
                      color: NSColor.systemTeal.withAlphaComponent(alpha), mono: true)
            let r = topRightRect()
            Draw.button(r, title: "Skip",
                        fill: NSColor.white.withAlphaComponent(alpha * (hoverPoint.map { r.contains($0) } ?? false ? 0.3 : 0.15)),
                        textColor: white)
        }

        particles.draw(alpha: alpha)
    }
}
