import Foundation
import UserNotifications

/// Pomodoro cycle phases — the same for every scenario.
enum Phase: String {
    case idle        // choosing a session
    case focus       // session running
    case done        // session finished
    case goalDone    // scenario reached a bigger goal (e.g. the whole road is done)
    case rest        // break
}

/// Engine state (shared by all scenarios). Persisted in UserDefaults.
final class EngineStore {
    private let d = UserDefaults.standard

    var phase: Phase {
        get { Phase(rawValue: d.string(forKey: "engine.phase") ?? "") ?? .idle }
        set { d.set(newValue.rawValue, forKey: "engine.phase") }
    }
    var endDate: Date? {
        get { let t = d.double(forKey: "engine.endDate"); return t > 0 ? Date(timeIntervalSince1970: t) : nil }
        set { d.set(newValue?.timeIntervalSince1970 ?? 0, forKey: "engine.endDate") }
    }
    var duration: TimeInterval {
        get { d.double(forKey: "engine.duration") }
        set { d.set(newValue, forKey: "engine.duration") }
    }
    var scenarioID: String? {
        get { d.string(forKey: "engine.scenario") }
        set { d.set(newValue, forKey: "engine.scenario") }
    }
}

enum Notifier {
    static func schedule(after seconds: TimeInterval, title: String, body: String) {
        let c = UNUserNotificationCenter.current()
        c.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let trig = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
            c.add(UNNotificationRequest(identifier: "notchtap.timer", content: content, trigger: trig))
        }
    }
    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["notchtap.timer"])
    }
}
