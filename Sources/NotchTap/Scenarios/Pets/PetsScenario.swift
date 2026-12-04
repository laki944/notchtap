import AppKit

/// "Pets" scenario: your pet naps in its basket while you focus — the window outside
/// turns from day to night as the session runs. When it ends the pet wakes up for playtime,
/// and on the break everyone plays in the yard. Four sessions make the pet your best friend
/// and a new friend joins the family (dog → cat → bunny).
final class PetsScenario: Scenario {
    override var id: String { "pets" }
    override var title: String { "Pets" }
    override var emoji: String { "🐾" }
    override var tagline: String { "Naps while you focus" }

    enum Kind: Int { case dog, cat, bunny }
    struct Pet { let name: String; let kind: Kind; let emoji: String; let species: String }
    static let pets: [Pet] = [
        .init(name: "Max", kind: .dog, emoji: "🐶", species: "puppy"),
        .init(name: "Luna", kind: .cat, emoji: "🐱", species: "kitten"),
        .init(name: "Coco", kind: .bunny, emoji: "🐰", species: "bunny"),
    ]
    static let bondGoal = 4

    // MARK: State

    private(set) var adopted: Int {
        get { max(1, min(Self.pets.count, defaults.integer(forKey: "pets.adopted"))) }
        set { defaults.set(newValue, forKey: "pets.adopted") }
    }
    private var currentIndex: Int {
        get { defaults.integer(forKey: "pets.current") }
        set { defaults.set(newValue, forKey: "pets.current") }
    }
    private(set) var bond: Int {
        get { defaults.integer(forKey: "pets.bond") }
        set { defaults.set(newValue, forKey: "pets.bond") }
    }
    private(set) var sessions: Int {
        get { defaults.integer(forKey: "pets.sessions") }
        set { defaults.set(newValue, forKey: "pets.sessions") }
    }

    var pet: Pet { Self.pets[min(max(currentIndex, 0), adopted - 1)] }
    /// Everyone in the family except the pet on duty.
    var others: [Pet] { Self.pets.prefix(adopted).filter { $0.kind != pet.kind } }
    var nextFriend: Pet? { adopted < Self.pets.count ? Self.pets[adopted] : nil }

    // MARK: Idle

    override func drawIdleHeader(alpha: Double) {
        let white = NSColor.white.withAlphaComponent(alpha)
        let dim = NSColor.white.withAlphaComponent(alpha * 0.55)
        text("\(pet.emoji) \(pet.name) is ready for a nap", at: NSPoint(x: bounds.midX, y: dropTop + 13), size: 13, weight: .bold, color: white)
        text("\(pet.name) sleeps while you focus, then it's playtime", at: NSPoint(x: bounds.midX, y: dropTop + 29), size: 10, color: dim)
        let gap: CGFloat = 18
        let x0 = bounds.midX - CGFloat(Self.bondGoal - 1) * gap / 2 - 30
        for i in 0..<Self.bondGoal {
            let c = NSPoint(x: x0 + CGFloat(i) * gap, y: dropTop + 46)
            let on = i < bond
            withAlpha(alpha * (on ? 1 : 0.3)) { drawPawHeart(center: c, size: 11, color: on ? .systemPink : .white) }
        }
        text("bond \(bond)/\(Self.bondGoal)", at: NSPoint(x: x0 + CGFloat(Self.bondGoal) * gap + 16, y: dropTop + 46), size: 10,
             weight: .semibold, color: dim)
    }

    override func chipSubtitle(for seconds: TimeInterval) -> String {
        seconds < 600 ? "😴 cat nap" : seconds < 1500 ? "💤 nap" : "🌙 long sleep"
    }

    override func drawIdleFooter(alpha: Double) {
        let family = Self.pets.prefix(adopted).map { "\($0.emoji) \($0.name)" }.joined(separator: " · ")
        text("family: \(family) · \(sessions) naps", at: NSPoint(x: bounds.midX, y: dropTop + 101), size: 9,
             color: .white.withAlphaComponent(alpha * 0.45))
    }

    override func barTexts() -> (left: String, right: String) {
        let left = phase == .focus ? "\(pet.emoji) \(pet.name) is napping" : "\(pet.emoji) \(pet.name)"
        return (left, "bond \(bond)/\(Self.bondGoal) ❤️")
    }

    // MARK: Session

    override func notification(seconds: TimeInterval) -> (title: String, body: String) {
        ("\(pet.name) is awake! 🐾", "Great focus — time to play with \(pet.name).")
    }
    override func restNotification() -> (title: String, body: String) {
        ("Playtime's over 🐾", "\(pet.name) is sleepy again — ready for another session?")
    }

    override func finish(silent: Bool) -> Bool {
        sessions += 1
        bond = min(Self.bondGoal, bond + 1)
        if !silent {
            particles.burst(at: NSPoint(x: bedX, y: floorY - 24), color: .systemPink, count: 12, speed: 30...80)
        }
        return bond >= Self.bondGoal
    }

    override func goalAcknowledged() {
        bond = 0
        if adopted < Self.pets.count {
            adopted += 1
            currentIndex = adopted - 1
        } else {
            currentIndex = (currentIndex + 1) % Self.pets.count
        }
    }

    override func focusSubtitle() -> String? {
        let p = progress
        return p < 0.08 ? "\(pet.name) is settling in" : p < 0.5 ? "\(pet.name) is napping" : p < 0.92 ? "\(pet.name) is dreaming" : "\(pet.name) is waking up"
    }
    override func doneTitle() -> String { "Playtime with \(pet.name)! 🐾" }
    override func goalTitle() -> String {
        if let n = nextFriend { return "\(pet.name) is your best friend! ❤️ \(n.name) wants to join" }
        return "\(pet.name) is your best friend! ❤️"
    }
    override var nextLabel: String { "😴 Another nap" }
    override var goalNextLabel: String { nextFriend.map { "\($0.emoji) Meet \($0.name)" } ?? "🐾 Next friend" }
    override var restIcon: String { pet.kind == .dog ? "🎾" : pet.kind == .cat ? "🦋" : "🥕" }
    override func restStatus() -> String {
        switch pet.kind {
        case .dog: return "playing fetch with \(pet.name)"
        case .cat: return "\(pet.name) is chasing a butterfly"
        case .bunny: return "\(pet.name) is hopping in the garden"
        }
    }
    override func compactDoneText() -> String { "🐾" }

    // MARK: Animation

    override func tick(dt: Double) {
        switch phase {
        case .done, .goalDone:
            if phase == .goalDone, Int(t * 10) % 3 == 0 {
                let colors: [NSColor] = [.systemPink, .systemYellow, .systemGreen, .systemBlue, .systemOrange]
                particles.add(Particle(x: .random(in: 0...bounds.width), y: dropTop, vx: .random(in: -20...20),
                                       vy: .random(in: 0...40), life: 1.6, color: colors.randomElement()!, size: 3))
            }
        case .rest:
            spawnYardParticles(dt: dt)
        default: break
        }
    }

    // MARK: Drawing

    override func drawScene(alpha: Double) {
        withAlpha(alpha) {
            switch phase {
            case .focus: drawNapRoom()
            case .done, .goalDone: drawPlaytime()
            case .rest: drawYard()
            case .idle: break
            }
        }
    }

    override func drawPreview(in r: NSRect) { drawPetsPreview(in: r) }

    override func drawCompactIcon(in r: NSRect) {
        switch phase {
        case .focus: drawSleepingIcon(in: r)
        case .done, .goalDone: text("🐾", at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .rest: text(restIcon, at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .idle: break
        }
    }
}
