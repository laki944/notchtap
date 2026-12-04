import AppKit
import Carbon.HIToolbox
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, UNUserNotificationCenterDelegate {
    private let road = RoadScenario()
    private let forest = ForestScenario()
    private let doctor = DoctorScenario()
    private let rocket = RocketScenario()
    private let pets = PetsScenario(), farm = FarmScenario()
    private lazy var view = EngineView(scenarios: [road, forest, doctor, rocket, pets, farm])
    private let panel = NotchPanel()
    private var statusItem: NSStatusItem!
    private var hotKeyRef: EventHotKeyRef?
    private let updater = Updater()

    func applicationDidFinishLaunching(_ note: Notification) {
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }

        panel.contentView = view
        view.onExpandChange = { [weak self] expanded in self?.panel.ignoresMouseEvents = !expanded }
        road.onCustomRoute = { [weak self] in self?.askCustomRoute() }
        view.makeMenu = { [weak self] in
            let m = NSMenu()
            self?.fillMenu(m)
            return m
        }
        layout()
        panel.orderFrontRegardless()
        view.start()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.layout() }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "sparkles.rectangle.stack", accessibilityDescription: "NotchTap")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        registerHotKey()
        if CommandLine.arguments.contains("--open") { view.setExpanded(true, pinFor: 5) }

        if CommandLine.arguments.contains("--install-update") {   // testing aid: update right away, no questions
            updater.check(userInitiated: false) { [weak self] in
                guard let self, let r = self.updater.available else { return }
                self.updater.install(r)
            }
        } else {
            updater.startAutomaticChecks()
        }
    }

    // The menu is rebuilt every time it opens, so checkmarks and states are always current.
    func menuNeedsUpdate(_ menu: NSMenu) { fillMenu(menu) }

    /// Shared by the menu bar icon and the ⋯ button / right-click in the notch panel.
    private func fillMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        let version = NSMenuItem(title: "NotchTap \(Updater.currentVersion)", action: nil, keyEquivalent: "")
        version.isEnabled = false
        menu.addItem(version)
        if let r = updater.available {
            let up = NSMenuItem(title: updater.busy ? "Downloading \(r.version)…" : "⬆︎ Update to \(r.version)…",
                                action: #selector(installUpdate), keyEquivalent: "")
            up.target = self
            up.isEnabled = !updater.busy
            menu.addItem(up)
        } else {
            menu.addItem(withTitle: "Check for updates…", action: #selector(checkForUpdates), keyEquivalent: "").target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Open / close  (⌃⌥Space)", action: #selector(toggle), keyEquivalent: "").target = self
        menu.addItem(.separator())

        let header = NSMenuItem(title: view.canSwitchScenario ? "Scenario" : "Scenario (after the session)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        for s in view.scenarios {
            let item = NSMenuItem(title: "\(s.emoji)  \(s.title)", action: #selector(pickScenario(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = s.id
            item.state = s === view.scenario ? .on : .off
            item.isEnabled = view.canSwitchScenario
            menu.addItem(item)
        }
        let choose = NSMenuItem(title: "Choose scenario…", action: #selector(openPicker), keyEquivalent: "")
        choose.target = self
        choose.isEnabled = view.canSwitchScenario
        menu.addItem(choose)
        menu.addItem(.separator())
        let newRoute = NSMenuItem(title: "New road…", action: #selector(newRouteFromMenu), keyEquivalent: "")
        newRoute.target = self
        newRoute.isEnabled = view.canSwitchScenario
        menu.addItem(newRoute)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Save screenshot", action: #selector(saveScreenshot), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "NotchTap on GitHub ↗", action: #selector(openRepo), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Support on Ko-fi ☕", action: #selector(openKofi), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quit NotchTap", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
    }

    /// Saves the open panel as a PNG in ~/Pictures/NotchTap, copies it to the clipboard and shows it in Finder.
    /// (Pictures, unlike Desktop, needs no folder-access prompt.)
    @objc private func saveScreenshot() {
        guard let rep = view.capturePanel(), let png = rep.representation(using: .png, properties: [:]) else { NSSound.beep(); return }
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/NotchTap", isDirectory: true)
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let url = dir.appendingPathComponent("NotchTap \(view.scenario.title) \(f.string(from: Date())).png")
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try png.write(to: url)
        } catch { NSSound.beep(); return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(png, forType: .png)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @objc private func openRepo() {
        NSWorkspace.shared.open(URL(string: "https://github.com/laki944/notchtap")!)
    }

    @objc private func checkForUpdates() { updater.check(userInitiated: true) }

    @objc private func installUpdate() {
        guard view.canSwitchScenario else {
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = "Finish the session first"
            a.informativeText = "NotchTap restarts to update. Install it when the timer isn't running."
            a.runModal()
            return
        }
        updater.offerInstall()
    }

    @objc private func openKofi() {
        NSWorkspace.shared.open(URL(string: "https://ko-fi.com/laki944")!)
    }

    private func layout() {
        let g = NotchGeometry.current()
        let w = g.notchRect.width + 2 * EngineView.sideWidth
        let h = g.barHeight + EngineView.dropHeight
        let frame = NSRect(x: g.notchRect.midX - w / 2, y: g.screen.frame.maxY - h, width: w, height: h)
        panel.setFrame(frame, display: false)
        view.frame = NSRect(origin: .zero, size: frame.size)
        view.notchWidth = g.notchRect.width
        view.barHeight = g.barHeight
        view.hasNotch = g.hasNotch
    }

    @objc func toggle() { view.setExpanded(!view.expanded, pinFor: view.expanded ? 0 : 4) }

    @objc private func openPicker() { view.openPicker() }

    @objc private func pickScenario(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        view.selectScenario(id)
        view.setExpanded(true, pinFor: 4)
    }

    @objc private func newRouteFromMenu() {
        view.selectScenario(road.id)
        askCustomRoute()
    }

    /// Dialog: from, to and how many meters, with a live time estimate while typing.
    func askCustomRoute() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "New road"
        alert.informativeText = "1 minute of focus = 1 meter of road."

        let from = NSTextField(string: ""); from.placeholderString = "From (e.g. Home)"
        let to = NSTextField(string: ""); to.placeholderString = "To (e.g. Gym)"
        let len = NSTextField(string: "300"); len.placeholderString = "Length in meters"
        let est = NSTextField(labelWithString: RoadScenario.estimate(300))
        est.textColor = .secondaryLabelColor
        est.font = .systemFont(ofSize: 11)

        let observer = NotificationCenter.default.addObserver(forName: NSControl.textDidChangeNotification,
                                                              object: len, queue: .main) { _ in
            let m = Double(len.stringValue.replacingOccurrences(of: ",", with: ".")) ?? 0
            est.stringValue = m > 0 ? RoadScenario.estimate(m) : "enter a number of meters"
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        func row(_ title: String, _ field: NSView) -> NSStackView {
            let l = NSTextField(labelWithString: title); l.alignment = .right
            l.widthAnchor.constraint(equalToConstant: 70).isActive = true
            field.widthAnchor.constraint(equalToConstant: 200).isActive = true
            return NSStackView(views: [l, field])
        }
        let stack = NSStackView(views: [row("From:", from), row("To:", to), row("Meters:", len), est])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.frame = NSRect(x: 0, y: 0, width: 290, height: 110)
        alert.accessoryView = stack
        alert.window.initialFirstResponder = from
        alert.addButton(withTitle: "Start building")
        alert.addButton(withTitle: "Cancel")

        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let m = Double(len.stringValue.replacingOccurrences(of: ",", with: ".")) ?? 0
        guard m > 0 else { return }
        let f = from.stringValue.trimmingCharacters(in: .whitespaces)
        let t = to.stringValue.trimmingCharacters(in: .whitespaces)
        road.startProject(from: f.isEmpty ? "Start" : f, to: t.isEmpty ? "Finish" : t, length: m)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.notification.request.identifier == "notchtap.update" {
            DispatchQueue.main.async { self.installUpdate() }
        }
        completionHandler()
    }

    // Global ⌃⌥Space hotkey via Carbon (no Accessibility permission needed).
    private func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { (NSApp.delegate as? AppDelegate)?.toggle() }
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x4E544150), id: 1)
        RegisterEventHotKey(UInt32(kVK_Space), UInt32(controlKey | optionKey), id,
                            GetApplicationEventTarget(), 0, &hotKeyRef)
    }
}
