import AppKit

/// "Rocket" scenario: every focus session is a space mission.
/// The session length picks the destination — longer focus flies farther.
/// The panel shows Earth, the target world and the rocket flying the transfer arc,
/// with live altitude and speed. Land on all five worlds to complete the Grand Tour.
final class RocketScenario: Scenario {
    override var id: String { "rocket" }
    override var title: String { "Rocket" }
    override var emoji: String { "🚀" }
    override var tagline: String { "Focus longer, fly farther" }

    struct Destination {
        let name: String
        let emoji: String
        /// Where the lander touches down (gas giants: one of their moons).
        let site: String
        let km: Double
        let cruise: Double          // km/h
        let radius: CGFloat         // drawn size in the flight view
        let base: NSColor, light: NSColor, dark: NSColor
        let ground: NSColor, groundDark: NSColor
        let skyTop: NSColor, skyBottom: NSColor
    }

    static let destinations: [Destination] = [
        .init(name: "Moon", emoji: "🌕", site: "the Moon", km: 384_400, cruise: 10_800, radius: 30,
              base: Art.rgb(0.70, 0.70, 0.72), light: Art.rgb(0.92, 0.92, 0.93), dark: Art.rgb(0.32, 0.32, 0.36),
              ground: Art.rgb(0.60, 0.60, 0.62), groundDark: Art.rgb(0.30, 0.30, 0.33),
              skyTop: Art.rgb(0, 0, 0.01), skyBottom: Art.rgb(0.02, 0.02, 0.05)),
        .init(name: "Venus", emoji: "✨", site: "Venus", km: 41_400_000, cruise: 38_200, radius: 40,
              base: Art.rgb(0.92, 0.80, 0.52), light: Art.rgb(1, 0.95, 0.78), dark: Art.rgb(0.55, 0.40, 0.18),
              ground: Art.rgb(0.62, 0.42, 0.22), groundDark: Art.rgb(0.32, 0.20, 0.10),
              skyTop: Art.rgb(0.55, 0.38, 0.14), skyBottom: Art.rgb(0.95, 0.72, 0.38)),
        .init(name: "Mars", emoji: "🔴", site: "Mars", km: 78_340_000, cruise: 39_600, radius: 36,
              base: Art.rgb(0.80, 0.38, 0.20), light: Art.rgb(0.98, 0.62, 0.42), dark: Art.rgb(0.38, 0.14, 0.08),
              ground: Art.rgb(0.74, 0.40, 0.22), groundDark: Art.rgb(0.40, 0.18, 0.10),
              skyTop: Art.rgb(0.20, 0.12, 0.12), skyBottom: Art.rgb(0.80, 0.55, 0.42)),
        .init(name: "Jupiter", emoji: "🟠", site: "Europa", km: 628_700_000, cruise: 52_000, radius: 68,
              base: Art.rgb(0.86, 0.72, 0.54), light: Art.rgb(0.98, 0.92, 0.80), dark: Art.rgb(0.50, 0.32, 0.20),
              ground: Art.rgb(0.90, 0.88, 0.84), groundDark: Art.rgb(0.55, 0.50, 0.46),
              skyTop: Art.rgb(0, 0, 0.01), skyBottom: Art.rgb(0.02, 0.02, 0.05)),
        .init(name: "Saturn", emoji: "🪐", site: "Titan", km: 1_275_000_000, cruise: 57_000, radius: 52,
              base: Art.rgb(0.90, 0.80, 0.58), light: Art.rgb(1, 0.95, 0.80), dark: Art.rgb(0.55, 0.44, 0.26),
              ground: Art.rgb(0.62, 0.45, 0.25), groundDark: Art.rgb(0.34, 0.22, 0.12),
              skyTop: Art.rgb(0.30, 0.20, 0.08), skyBottom: Art.rgb(0.82, 0.56, 0.26)),
    ]

    static func destinationIndex(for seconds: TimeInterval) -> Int {
        seconds < 450 ? 0 : seconds < 750 ? 1 : seconds < 1200 ? 2 : seconds < 2100 ? 3 : 4
    }

    // MARK: State

    private var destIndex: Int {
        get { defaults.integer(forKey: "rocket.dest") }
        set { defaults.set(newValue, forKey: "rocket.dest") }
    }
    private var lastDestIndex: Int {
        get { defaults.integer(forKey: "rocket.lastDest") }
        set { defaults.set(newValue, forKey: "rocket.lastDest") }
    }
    private(set) var missions: Int {
        get { defaults.integer(forKey: "rocket.missions") }
        set { defaults.set(newValue, forKey: "rocket.missions") }
    }
    private(set) var visited: Set<Int> {
        get { Set((defaults.array(forKey: "rocket.visited") as? [Int]) ?? []) }
        set { defaults.set(Array(newValue).sorted(), forKey: "rocket.visited") }
    }

    var dest: Destination { Self.destinations[min(max(destIndex, 0), Self.destinations.count - 1)] }
    var lastDest: Destination { Self.destinations[min(max(lastDestIndex, 0), Self.destinations.count - 1)] }

    // MARK: Flight model (for the HUD)

    enum Stage { case liftoff, orbit, cruise, approach, landing }
    var stage: Stage {
        let p = progress
        return p < 0.05 ? .liftoff : p < 0.1 ? .orbit : p < 0.9 ? .cruise : p < 0.96 ? .approach : .landing
    }

    /// Distance from Earth in km.
    var altitude: Double {
        let p = progress
        if p < 0.08 { return 400 * pow(p / 0.08, 2) }
        let k = (p - 0.08) / 0.92
        return 400 + (dest.km - 400) * (k * k * (3 - 2 * k) * 0.35 + k * 0.65)
    }

    /// Speed in km/h: climb to orbit, burn to cruise, slow down to land.
    var speed: Double {
        let p = progress, v = dest.cruise
        let jitter = 1 + 0.002 * sin(t * 3.1) + 0.001 * sin(t * 7.7)
        if p < 0.05 { return 28_000 * Double(Art.ease(p / 0.05)) * jitter }
        if p < 0.1 { return (28_000 + (v - 28_000) * Art.ease((p - 0.05) / 0.05)) * jitter }
        if p < 0.9 { return v * (1 - 0.12 * (p - 0.1) / 0.8) * jitter }
        let k = (p - 0.9) / 0.1
        return max(0, v * 0.88 * (1 - Art.ease(k)) + 7 * (1 - k)) * jitter
    }

    static func km(_ v: Double) -> String {
        if v >= 1e9 { return String(format: "%.2fB km", v / 1e9) }
        if v >= 1e6 { return String(format: "%.1fM km", v / 1e6) }
        let f = NumberFormatter(); f.numberStyle = .decimal; f.maximumFractionDigits = 0
        return (f.string(from: NSNumber(value: v)) ?? "\(Int(v))") + " km"
    }
    static func kmh(_ v: Double) -> String {
        let f = NumberFormatter(); f.numberStyle = .decimal; f.maximumFractionDigits = 0
        return (f.string(from: NSNumber(value: v)) ?? "\(Int(v))") + " km/h"
    }

    // MARK: Idle

    override func drawIdleHeader(alpha: Double) {
        let white = NSColor.white.withAlphaComponent(alpha)
        let dim = NSColor.white.withAlphaComponent(alpha * 0.55)
        text("Mission control · pick a destination", at: NSPoint(x: bounds.midX, y: dropTop + 13), size: 13, weight: .bold, color: white)
        text("longer focus flies farther", at: NSPoint(x: bounds.midX, y: dropTop + 29), size: 10, color: dim)

        // the Grand Tour: five worlds, visited ones lit up
        let gap: CGFloat = 26
        let x0 = bounds.midX - 2 * gap - 30
        for (i, d) in Self.destinations.enumerated() {
            let c = NSPoint(x: x0 + CGFloat(i) * gap, y: dropTop + 46)
            let seen = visited.contains(i)
            withAlpha(alpha * (seen ? 1 : 0.6)) { drawPlanet(d, center: c, radius: i == 3 ? 6.5 : i == 0 ? 4.5 : 5.5, small: true) }
            if seen { text("✓", at: NSPoint(x: c.x + 6, y: c.y + 5), size: 7, weight: .heavy, color: Art.rgb(0.4, 1, 0.5, alpha)) }
        }
        text("tour \(visited.count)/\(Self.destinations.count)", at: NSPoint(x: x0 + 5 * gap + 14, y: dropTop + 46), size: 10,
             weight: .semibold, color: dim)
    }

    override func chipSubtitle(for seconds: TimeInterval) -> String {
        let d = Self.destinations[Self.destinationIndex(for: seconds)]
        return "\(d.emoji) \(d.name)"
    }

    override func drawIdleFooter(alpha: Double) {
        text("missions flown \(missions) · Moon → Venus → Mars → Jupiter → Saturn", at: NSPoint(x: bounds.midX, y: dropTop + 101),
             size: 9, color: .white.withAlphaComponent(alpha * 0.45))
    }

    override func barTexts() -> (left: String, right: String) {
        let left = phase == .focus ? "🚀 to \(dest.name) · \(Int(progress * 100))%" : "missions \(missions)"
        return (left, "tour \(visited.count)/\(Self.destinations.count) 🪐")
    }

    // MARK: Session

    override func begin(seconds: TimeInterval) {
        destIndex = Self.destinationIndex(for: seconds)
    }

    override func notification(seconds: TimeInterval) -> (title: String, body: String) {
        ("Touchdown on \(dest.site)! 🚀", "Mission complete — \(Self.km(dest.km)) flown. Time for a break.")
    }

    override func restNotification() -> (title: String, body: String) {
        ("Break's over 🧑‍🚀", "Back in the capsule — mission control is ready for the next launch.")
    }

    override func finish(silent: Bool) -> Bool {
        missions += 1
        lastDestIndex = destIndex
        var v = visited; v.insert(destIndex); visited = v
        if !silent {
            let x = rocketParkX
            particles.burst(at: NSPoint(x: x, y: surfaceY(x) - 2), color: lastDest.ground, count: 16, speed: 20...60, size: 2.5)
        }
        return v.count >= Self.destinations.count
    }

    override func goalAcknowledged() { visited = [] }

    override func focusSubtitle() -> String? {
        switch stage {
        case .liftoff: return "liftoff!"
        case .orbit: return "leaving Earth orbit"
        case .cruise: return "cruising to \(dest.name)"
        case .approach: return "approach burn"
        case .landing: return "landing on \(dest.site)"
        }
    }
    override func doneTitle() -> String {
        let d = lastDest
        return d.site == d.name || d.site == "the Moon" ? "Touchdown on \(d.site)! 🚀" : "Touchdown on \(d.site), moon of \(d.name)! 🚀"
    }
    override func goalTitle() -> String { "Grand Tour complete! 🪐 \(Self.destinations.count)/\(Self.destinations.count) worlds" }
    override var nextLabel: String { "🚀 Next launch" }
    override var goalNextLabel: String { "🚀 New tour" }
    override var restIcon: String { "🧑‍🚀" }
    override func restStatus() -> String {
        progress < 0.1 ? "suiting up for a walk" : progress < 0.85 ? "collecting samples on \(lastDest.site)" : "back to the ship"
    }
    override func compactDoneText() -> String { "🚀" }

    // MARK: Animation

    override func tick(dt: Double) {
        switch phase {
        case .focus:
            spawnExhaust(dt: dt)
        case .done, .goalDone:
            if phase == .goalDone, Int(t * 10) % 3 == 0 {
                let colors: [NSColor] = [.systemPink, .systemYellow, .systemGreen, .systemBlue, .systemOrange]
                particles.add(Particle(x: .random(in: 0...bounds.width), y: dropTop, vx: .random(in: -20...20),
                                       vy: .random(in: 0...40), life: 1.6, color: colors.randomElement()!, size: 3))
            }
        case .rest:
            spawnDust(dt: dt)
        case .idle: break
        }
    }

    // MARK: Drawing

    override func drawScene(alpha: Double) {
        withAlpha(alpha) {
            switch phase {
            case .focus: drawFlight()
            case .done, .goalDone: drawSurface(lastDest, rest: false)
            case .rest: drawSurface(lastDest, rest: true)
            case .idle: break
            }
        }
    }

    override func drawPreview(in r: NSRect) { drawRocketPreview(in: r) }

    override func drawCompactIcon(in r: NSRect) {
        switch phase {
        case .focus:
            drawRocketIcon(in: r)
        case .done, .goalDone:
            drawPlanet(lastDest, center: NSPoint(x: r.midX, y: r.midY), radius: lastDestIndex >= 3 ? 7 : 8, small: true)
        case .rest:
            text("🧑‍🚀", at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .idle: break
        }
    }
}
