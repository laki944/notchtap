// NotchTap — a pomodoro timer around the MacBook notch, with scenarios (road building, forest, …).
//
//  Engine/      notch panel, timer, phases, notifications, shared UI
//  Scenarios/   each scenario draws its own scene and decides what a session earns
//  App/         menu bar icon, ⌃⌥Space hotkey, dialogs

import AppKit

if let i = CommandLine.arguments.firstIndex(of: "--logo"), i + 1 < CommandLine.arguments.count {
    Logo.write(dir: CommandLine.arguments[i + 1])
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of: "--gallery"), i + 1 < CommandLine.arguments.count {
    Snapshot.gallery(dir: CommandLine.arguments[i + 1])
    exit(0)
}
if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
    let args = CommandLine.arguments
    Snapshot.run(dir: args[i + 1], only: i + 2 < args.count ? args[i + 2] : nil)
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
