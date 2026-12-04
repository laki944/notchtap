import AppKit

/// Base class for a scenario (road, forest, …).
///
/// The engine runs the timer, phases, notifications, the panel and shared UI (duration buttons,
/// countdown, "Give up", break/next). A scenario draws its own scene, supplies the copy
/// and decides what a session "earns" (meters of road, a tree in the forest…).
///
/// Panel layout (y grows downward, `dropTop` = bottom edge of the menu bar):
///   menu bar strip (0 … dropTop):     left/right of the notch — `barTexts`
///   header (dropTop … +56):            `drawIdleHeader`
///   duration buttons (+62 … +90):      engine (subtitle from `chipSubtitle`)
///   footer (+94 … +110):               `drawIdleFooter` / `clickIdle`
/// During focus the engine owns the top-left corner (countdown) and top-right (Give up);
/// when a session ends, the top centre (title and two buttons). The rest is the scene.
class Scenario {
    var host: EngineView!

    // MARK: Identity
    var id: String { fatalError("override") }
    var title: String { "" }
    var emoji: String { "" }
    /// Short tagline on the picker card.
    var tagline: String { "" }
    /// Small animated preview on the card (about 150×44).
    func drawPreview(in r: NSRect) {}

    // MARK: Engine shortcuts
    var bounds: NSRect { host.bounds }
    var barHeight: CGFloat { host.barHeight }
    var notchWidth: CGFloat { host.notchWidth }
    var dropTop: CGFloat { host.barHeight }
    var groundY: CGFloat { host.bounds.height - 26 }
    var t: Double { host.sceneT }
    var particles: Particles { host.particles }
    var testMode: Bool { host.testMode }
    var phase: Phase { host.store.phase }
    var progress: Double { host.progress }
    let defaults = UserDefaults.standard

    func hovered(_ r: NSRect) -> Bool { host.hoverPoint.map { r.contains($0) } ?? false }
    func hoverMul(_ r: NSRect, _ base: Double) -> Double { hovered(r) ? min(1, base * 2) : base }

    func text(_ s: String, at c: NSPoint, size: CGFloat, weight: NSFont.Weight = .regular,
              color: NSColor, mono: Bool = false) {
        Draw.text(s, at: c, size: size, weight: weight, color: color, mono: mono)
    }
    func stroke(_ c: NSColor, _ w: CGFloat, _ segs: [NSPoint]...) { Draw.stroke(c, w, segs) }
    func withAlpha(_ a: Double, _ body: () -> Void) { Draw.withAlpha(a, body) }
    func button(_ r: NSRect, title: String, fill: NSColor, textColor: NSColor, size: CGFloat = 11) {
        Draw.button(r, title: title, fill: fill, textColor: textColor, size: size)
    }

    // MARK: Choosing a session (idle phase)

    /// When `true`, the scenario draws and handles the whole idle screen itself (e.g. road picker, forest gallery).
    var customIdle: Bool { false }
    func drawCustomIdle(alpha: Double) {}
    func clickCustomIdle(_ p: NSPoint) {}

    func drawIdleHeader(alpha: Double) {}
    func chipSubtitle(for seconds: TimeInterval) -> String { "" }
    func drawIdleFooter(alpha: Double) {}
    /// Return `true` if the click was handled.
    func clickIdle(_ p: NSPoint) -> Bool { false }

    /// The panel collapsed (e.g. close the gallery).
    func panelCollapsed() {}

    /// Text left and right of the notch while the panel is open.
    func barTexts() -> (left: String, right: String) { ("", "") }

    // MARK: Session

    func begin(seconds: TimeInterval) {}
    func notification(seconds: TimeInterval) -> (title: String, body: String) { ("Session complete", "Time for a break!") }
    func restNotification() -> (title: String, body: String) { ("Break's over", "Ready for another session?") }
    /// The session finished; grant the reward. Return `true` if this reached a bigger goal.
    func finish(silent: Bool) -> Bool { false }
    func abandon() {}
    /// The user acknowledged the reached goal (e.g. start a new road).
    func goalAcknowledged() {}

    func focusSubtitle() -> String? { nil }
    func doneTitle() -> String { "Done!" }
    func goalTitle() -> String { "Goal reached! 🎉" }
    var nextLabel: String { "▶ Next" }
    var goalNextLabel: String { "▶ New goal" }
    var restIcon: String { "☕" }
    func restStatus() -> String { "take a breather" }

    // MARK: Drawing and animation

    /// Scene for the focus / done / goalDone / rest phases.
    func drawScene(alpha: Double) {}
    /// Icon left of the notch when collapsed.
    func drawCompactIcon(in r: NSRect) {}
    func compactDoneText() -> String { "✓" }
    /// Called 60× per second while the panel is open.
    func tick(dt: Double) {}
}
