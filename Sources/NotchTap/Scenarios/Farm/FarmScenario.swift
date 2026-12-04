import AppKit

/// "Farm" scenario: a farm through the seasons. Every session you sow, water and harvest
/// a crop; four harvests make a season (spring carrots → summer sunflowers → autumn pumpkins
/// → winter cabbages). Longer sessions plant more rows. On the break the farmer sits on the
/// tractor with a glass of lemonade.
final class FarmScenario: Scenario {
    override var id: String { "farm" }
    override var title: String { "Farm" }
    override var emoji: String { "🌾" }
    override var tagline: String { "Sow, water, harvest" }

    struct Season { let name: String; let emoji: String; let crop: String; let cropEmoji: String }
    static let seasons: [Season] = [
        .init(name: "Spring", emoji: "🌸", crop: "carrots", cropEmoji: "🥕"),
        .init(name: "Summer", emoji: "☀️", crop: "sunflowers", cropEmoji: "🌻"),
        .init(name: "Autumn", emoji: "🍂", crop: "pumpkins", cropEmoji: "🎃"),
        .init(name: "Winter", emoji: "❄️", crop: "cabbages", cropEmoji: "🥬"),
    ]
    static let harvestsPerSeason = 4

    // MARK: State

    private(set) var seasonIndex: Int {
        get { defaults.integer(forKey: "farm.season") % Self.seasons.count }
        set { defaults.set(newValue % Self.seasons.count, forKey: "farm.season") }
    }
    private(set) var harvests: Int {
        get { defaults.integer(forKey: "farm.harvests") }
        set { defaults.set(newValue, forKey: "farm.harvests") }
    }
    private(set) var year: Int {
        get { max(1, defaults.integer(forKey: "farm.year")) }
        set { defaults.set(newValue, forKey: "farm.year") }
    }
    private(set) var total: Int {
        get { defaults.integer(forKey: "farm.total") }
        set { defaults.set(newValue, forKey: "farm.total") }
    }
    /// Rows planted this session (1–3), chosen by the session length.
    private(set) var rows: Int {
        get { max(1, min(3, defaults.integer(forKey: "farm.rows"))) }
        set { defaults.set(newValue, forKey: "farm.rows") }
    }

    var season: Season { Self.seasons[seasonIndex] }
    var nextSeason: Season { Self.seasons[(seasonIndex + 1) % Self.seasons.count] }
    static func rows(for seconds: TimeInterval) -> Int { seconds < 600 ? 1 : seconds < 1500 ? 2 : 3 }

    enum Stage { case sow, water, harvest }
    var stage: Stage { progress < 0.15 ? .sow : progress < 0.8 ? .water : .harvest }

    // MARK: Idle

    override func drawIdleHeader(alpha: Double) {
        let white = NSColor.white.withAlphaComponent(alpha)
        let dim = NSColor.white.withAlphaComponent(alpha * 0.55)
        text("\(season.emoji) \(season.name) on the farm · growing \(season.crop)", at: NSPoint(x: bounds.midX, y: dropTop + 13),
             size: 13, weight: .bold, color: white)
        text("sow, water, harvest · \(Self.harvestsPerSeason) harvests make a season", at: NSPoint(x: bounds.midX, y: dropTop + 29),
             size: 10, color: dim)
        let gap: CGFloat = 22
        let x0 = bounds.midX - CGFloat(Self.harvestsPerSeason - 1) * gap / 2 - 30
        for i in 0..<Self.harvestsPerSeason {
            let c = NSPoint(x: x0 + CGFloat(i) * gap, y: dropTop + 47)
            withAlpha(alpha * (i < harvests ? 1 : 0.3)) { drawCrate(at: c, scale: 0.75, filled: i < harvests, season: seasonIndex) }
        }
        text("year \(year)", at: NSPoint(x: x0 + CGFloat(Self.harvestsPerSeason) * gap + 12, y: dropTop + 46), size: 10,
             weight: .semibold, color: dim)
    }

    override func chipSubtitle(for seconds: TimeInterval) -> String {
        switch Self.rows(for: seconds) {
        case 1: return "🌱 1 row"
        case 2: return "🌿 2 rows"
        default: return "🌾 3 rows"
        }
    }

    override func drawIdleFooter(alpha: Double) {
        text("year \(year) · \(total) harvests · 🌸 → ☀️ → 🍂 → ❄️", at: NSPoint(x: bounds.midX, y: dropTop + 101), size: 9,
             color: .white.withAlphaComponent(alpha * 0.45))
    }

    override func barTexts() -> (left: String, right: String) {
        let left: String
        if phase == .focus {
            switch stage {
            case .sow: left = "🌱 sowing \(season.crop)"
            case .water: left = "💧 watering \(season.crop)"
            case .harvest: left = "\(season.cropEmoji) harvesting"
            }
        } else { left = "\(season.emoji) \(season.name), year \(year)" }
        return (left, "\(season.emoji) \(harvests)/\(Self.harvestsPerSeason)")
    }

    // MARK: Session

    override func begin(seconds: TimeInterval) { rows = Self.rows(for: seconds) }

    override func notification(seconds: TimeInterval) -> (title: String, body: String) {
        ("\(season.crop.capitalized) harvested! \(season.cropEmoji)", "Great focus — the crates are full. Lemonade break on the tractor 🍋")
    }
    override func restNotification() -> (title: String, body: String) {
        ("Break's over 🚜", "The field is waiting — time to plant again.")
    }

    override func finish(silent: Bool) -> Bool {
        harvests += 1
        total += 1
        if !silent {
            particles.burst(at: NSPoint(x: crateX, y: barnBase - 6), color: cropColor(seasonIndex), count: 12, speed: 30...70)
        }
        return harvests >= Self.harvestsPerSeason
    }

    override func goalAcknowledged() {
        harvests = 0
        if seasonIndex == Self.seasons.count - 1 { year += 1 }
        seasonIndex += 1
    }

    override func focusSubtitle() -> String? {
        switch stage {
        case .sow: return "sowing \(season.crop)"
        case .water: return "watering the \(season.crop)"
        case .harvest: return "harvesting \(season.crop)"
        }
    }
    override func doneTitle() -> String { "\(season.crop.capitalized) harvested! \(season.cropEmoji)" }
    override func goalTitle() -> String { "\(season.name) is over — \(Self.harvestsPerSeason) harvests! \(nextSeason.emoji) \(nextSeason.name) begins" }
    override var nextLabel: String { "🌱 Plant again" }
    override var goalNextLabel: String { "\(nextSeason.emoji) Start \(nextSeason.name.lowercased())" }
    override var restIcon: String { "🍋" }
    override func restStatus() -> String { progress < 0.9 ? "lemonade on the tractor" : "back to the field soon" }
    override func compactDoneText() -> String { season.cropEmoji }

    // MARK: Animation

    override func tick(dt: Double) {
        guard phase != .idle else { return }
        spawnWeather(dt: dt)
        switch phase {
        case .focus: spawnWork(dt: dt)
        case .rest: spawnTractorSmoke(dt: dt)
        case .goalDone:
            if Int(t * 10) % 3 == 0 {
                let colors: [NSColor] = [.systemPink, .systemYellow, .systemGreen, .systemBlue, .systemOrange]
                particles.add(Particle(x: .random(in: 0...bounds.width), y: dropTop, vx: .random(in: -20...20),
                                       vy: .random(in: 0...40), life: 1.6, color: colors.randomElement()!, size: 3))
            }
        default: break
        }
    }

    // MARK: Drawing

    override func drawScene(alpha: Double) {
        withAlpha(alpha) {
            switch phase {
            case .focus: drawFarmWork()
            case .done, .goalDone: drawFarmDone()
            case .rest: drawFarmBreak()
            case .idle: break
            }
        }
    }

    override func drawPreview(in r: NSRect) { drawFarmPreview(in: r) }

    override func drawCompactIcon(in r: NSRect) {
        switch phase {
        case .focus: drawSproutIcon(in: r)
        case .done, .goalDone: text(season.cropEmoji, at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .rest: text("🍋", at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .idle: break
        }
    }
}
