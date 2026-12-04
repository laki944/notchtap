import AppKit

/// "Surgeon" scenario: every focus session is one operation.
/// Prep → operate → stitch. A shift is 4 operations (a classic pomodoro cycle),
/// and on the break the doctor grabs a coffee while the patient sleeps.
final class DoctorScenario: Scenario {
    override var id: String { "doctor" }
    override var title: String { "Surgeon" }
    override var emoji: String { "🩺" }
    override var tagline: String { "Save patients — 1 surgery per session" }

    override func drawPreview(in r: NSRect) {
        let yb = r.midY + 4
        let path = NSBezierPath()
        let n = Int(r.width)
        for i in 0..<n {
            var ph = (Double(i) - t * 40).truncatingRemainder(dividingBy: 38)
            if ph < 0 { ph += 38 }
            let dy: CGFloat = ph < 2 ? -15 : ph < 4 ? 6 : (ph > 10 && ph < 15) ? -3 : 0
            let pt = NSPoint(x: r.minX + CGFloat(i), y: yb + dy)
            i == 0 ? path.move(to: pt) : path.line(to: pt)
        }
        path.lineWidth = 1.4
        NSColor(calibratedRed: 0.3, green: 1, blue: 0.5, alpha: 1).setStroke()
        path.stroke()
        let beat: CGFloat = (t * 1.05).truncatingRemainder(dividingBy: 1) < 0.15 ? 1.2 : 1
        drawHeart(center: NSPoint(x: r.minX + 18, y: r.minY + 14), size: 14 * beat, color: .systemPink)
        text("72 bpm", at: NSPoint(x: r.maxX - 22, y: r.minY + 10), size: 8, weight: .bold,
             color: NSColor(calibratedRed: 0.3, green: 1, blue: 0.5, alpha: 1))
    }

    static let shiftSize = 4

    struct Patient { let name: String; let age: Int; let problem: String }
    static let patients: [Patient] = [
        .init(name: "Mark", age: 34, problem: "appendicitis"),
        .init(name: "Anna", age: 27, problem: "broken arm"),
        .init(name: "Peter", age: 61, problem: "knee surgery"),
        .init(name: "Helen", age: 45, problem: "hip replacement"),
        .init(name: "Luke", age: 8, problem: "swallowed a toy brick"),
        .init(name: "Mia", age: 52, problem: "heart bypass"),
        .init(name: "Nick", age: 39, problem: "gallbladder removal"),
        .init(name: "Sara", age: 19, problem: "torn knee ligament"),
        .init(name: "George", age: 70, problem: "cataract surgery"),
        .init(name: "Tess", age: 31, problem: "spine surgery"),
        .init(name: "Leo", age: 12, problem: "broken leg (football)"),
        .init(name: "Nina", age: 41, problem: "tonsillectomy"),
    ]

    // MARK: State

    private var patientIndex: Int {
        get { defaults.integer(forKey: "doctor.patient") }
        set { defaults.set(newValue, forKey: "doctor.patient") }
    }
    private var lastPatientIndex: Int {
        get { defaults.integer(forKey: "doctor.lastPatient") }
        set { defaults.set(newValue, forKey: "doctor.lastPatient") }
    }
    private(set) var shift: Int {
        get { defaults.integer(forKey: "doctor.shift") }
        set { defaults.set(newValue, forKey: "doctor.shift") }
    }
    private(set) var saved: Int {
        get { defaults.integer(forKey: "doctor.saved") }
        set { defaults.set(newValue, forKey: "doctor.saved") }
    }
    private var savedToday: Int {
        get { defaults.string(forKey: "doctor.day") == Self.dayKey() ? defaults.integer(forKey: "doctor.today") : 0 }
        set { defaults.set(Self.dayKey(), forKey: "doctor.day"); defaults.set(newValue, forKey: "doctor.today") }
    }
    private static func dayKey() -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(c.year!)-\(c.month!)-\(c.day!)"
    }

    var patient: Patient { Self.patients[abs(patientIndex) % Self.patients.count] }
    var lastPatient: Patient { Self.patients[abs(lastPatientIndex) % Self.patients.count] }

    /// Operation stage based on session progress.
    enum Stage { case prep, operate, stitch }
    var stage: Stage { progress < 0.1 ? .prep : progress < 0.8 ? .operate : .stitch }

    // MARK: Idle

    override func drawIdleHeader(alpha: Double) {
        let white = NSColor.white.withAlphaComponent(alpha)
        let dim = NSColor.white.withAlphaComponent(alpha * 0.55)
        text("Next patient: \(patient.name), \(patient.age)", at: NSPoint(x: bounds.midX, y: dropTop + 13),
             size: 13, weight: .bold, color: white)
        text(patient.problem, at: NSPoint(x: bounds.midX, y: dropTop + 29), size: 10, color: dim)

        // shift: 4 beds
        let n = Self.shiftSize
        let gap: CGFloat = 20
        let x0 = bounds.midX - CGFloat(n - 1) * gap / 2 - 30
        for i in 0..<n {
            let c = NSPoint(x: x0 + CGFloat(i) * gap, y: dropTop + 46)
            let done = i < shift
            (done ? NSColor.systemGreen : NSColor.white.withAlphaComponent(0.15)).withAlphaComponent(alpha * (done ? 0.9 : 0.4)).setFill()
            NSBezierPath(ovalIn: NSRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)).fill()
            if done { text("✓", at: c, size: 8, weight: .heavy, color: .white.withAlphaComponent(alpha)) }
        }
        text("shift \(shift)/\(n)", at: NSPoint(x: x0 + CGFloat(n) * gap + 18, y: dropTop + 46), size: 10,
             weight: .semibold, color: dim)
    }

    override func chipSubtitle(for seconds: TimeInterval) -> String {
        seconds < 600 ? "🩹 minor" : seconds < 1500 ? "🩺 standard" : "🫀 major"
    }

    override func drawIdleFooter(alpha: Double) {
        text("saved today \(savedToday) · total \(saved) ❤️", at: NSPoint(x: bounds.midX, y: dropTop + 101),
             size: 9, color: .white.withAlphaComponent(alpha * 0.45))
    }

    override func barTexts() -> (left: String, right: String) {
        let who = phase == .focus ? "🩺 \(patient.name) · \(patient.problem)" : "shift \(shift)/\(Self.shiftSize)"
        return (who, "saved \(saved) ❤️")
    }

    // MARK: Session

    override func notification(seconds: TimeInterval) -> (title: String, body: String) {
        if shift + 1 >= Self.shiftSize {
            return ("Shift complete! 🏥", "\(patient.name) is doing fine — \(Self.shiftSize) surgeries done. Get some rest!")
        }
        return ("Surgery successful! ❤️", "\(patient.name) is waking up and doing well. Time for a break.")
    }

    override func restNotification() -> (title: String, body: String) {
        ("Break's over ☕", "The doctor is back in the OR — the next patient is waiting.")
    }

    override func finish(silent: Bool) -> Bool {
        shift += 1
        saved += 1
        savedToday += 1
        lastPatientIndex = patientIndex
        var next = Int.random(in: 0..<Self.patients.count)
        if next == patientIndex % Self.patients.count { next = (next + 1) % Self.patients.count }
        patientIndex = next
        if !silent {
            particles.burst(at: NSPoint(x: bounds.midX - 64, y: tableTop - 12), color: .systemPink, count: 14, speed: 30...90)
        }
        return shift >= Self.shiftSize
    }

    override func goalAcknowledged() { shift = 0 }

    override func focusSubtitle() -> String? {
        switch stage {
        case .prep: return "prep · anesthesia"
        case .operate: return "surgery in progress"
        case .stitch: return "stitching up"
        }
    }
    override func doneTitle() -> String { "\(lastPatient.name) is fine! Surgery successful ❤️" }
    override func goalTitle() -> String { "Shift complete! 🏥 \(Self.shiftSize)/\(Self.shiftSize)" }
    override var nextLabel: String { "🩺 Next patient" }
    override var goalNextLabel: String { "🏥 New shift" }
    override var restIcon: String { "☕" }
    override func restStatus() -> String {
        progress < 0.12 ? "doctor heading for coffee" : progress < 0.88 ? "doctor having coffee ☕" : "back to the OR"
    }
    override func compactDoneText() -> String { "❤️" }

    // MARK: Animation

    override func tick(dt: Double) {
        switch phase {
        case .focus where stage == .operate:
            if Double.random(in: 0..<1) < 0.05 {
                let tip = toolTip()
                particles.add(Particle(x: tip.x, y: tip.y, vx: .random(in: -20...20), vy: .random(in: -40 ... -10),
                                       life: 0.6, color: .systemCyan, size: 1.8, gravity: 40, decay: 2))
            }
        case .done, .goalDone:
            if Double.random(in: 0..<1) < 0.06 {
                particles.add(Particle(x: bounds.midX - 64 + .random(in: -4...4), y: tableTop - 16, vx: .random(in: -8...8),
                                       vy: -25, life: 1, color: .systemPink, size: 3.5, gravity: -10, decay: 0.7))
            }
            if phase == .goalDone, Int(t * 10) % 3 == 0 {
                let colors: [NSColor] = [.systemPink, .systemYellow, .systemGreen, .systemBlue, .systemOrange]
                particles.add(Particle(x: .random(in: 0...bounds.width), y: dropTop, vx: .random(in: -20...20),
                                       vy: .random(in: 0...40), life: 1.6, color: colors.randomElement()!, size: 3))
            }
        case .rest:
            if isDrinking, Double.random(in: 0..<1) < 0.12 {
                particles.add(Particle(x: cupPosition.x + 1 + .random(in: -1.5...1.5), y: cupPosition.y - 6, vx: .random(in: -4...4),
                                       vy: -12, life: 1, color: NSColor(calibratedWhite: 0.85, alpha: 0.5),
                                       size: 2.5, gravity: -6, decay: 0.9))
            }
        default: break
        }
    }

    // MARK: Drawing

    override func drawScene(alpha: Double) {
        withAlpha(alpha) {
            switch phase {
            case .focus:
                let p = progress
                let incision = stage == .prep ? 0 : min(1, CGFloat((p - 0.1) / 0.15))
                let stitches = stage == .stitch ? Int(((p - 0.8) / 0.2) * 7) : 0
                drawRoom(lamp: stage == .prep ? CGFloat(p / 0.1) : 1)
                drawOperatingRoom(doctor: stage == .prep ? .prep : stage == .operate ? .operate : .stitch,
                                  awake: false, mask: true, incision: incision, stitches: stitches, bandage: false)
            case .done, .goalDone:
                drawRoom(lamp: 0)
                drawOperatingRoom(doctor: .wave, awake: true, mask: false, incision: 0, stitches: 0, bandage: true)
            case .rest:
                drawRoom(lamp: 0)
                drawOperatingRoom(doctor: .away, awake: false, mask: false, incision: 0, stitches: 0, bandage: true)
                drawCoffeeBreak()
            case .idle: break
            }
        }
    }

    override func drawCompactIcon(in r: NSRect) {
        switch phase {
        case .focus:
            let beat = (t * 1.2).truncatingRemainder(dividingBy: 1) < 0.14 ? 1.25 : 1.0
            drawHeart(center: NSPoint(x: r.midX, y: r.midY + 1), size: 13 * CGFloat(beat), color: .systemPink)
        case .done, .goalDone:
            text("❤️", at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .rest:
            text("☕", at: NSPoint(x: r.midX, y: r.midY), size: 13, color: .white)
        case .idle: break
        }
    }
}
