// NotchTap — a pomodoro timer around the MacBook notch, with scenarios (road building, forest, …).
//
//  Engine/      notch panel, timer, phases, notifications, shared UI
//  Scenarios/   each scenario draws its own scene and decides what a session earns
//  App/         menu bar icon, ⌃⌥Space hotkey, dialogs

import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
