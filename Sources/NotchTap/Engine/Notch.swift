import AppKit

/// Where the notch is on screen (or a "fake" notch on Macs without one).
struct NotchGeometry {
    let screen: NSScreen
    let notchRect: NSRect   // global coordinates
    let barHeight: CGFloat
    let hasNotch: Bool

    static func current() -> NotchGeometry {
        let screen = NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens[0]
        let f = screen.frame
        if screen.safeAreaInsets.top > 0,
           let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea {
            let h = screen.safeAreaInsets.top
            let w = f.width - l.width - r.width
            return .init(screen: screen,
                         notchRect: NSRect(x: f.midX - w / 2, y: f.maxY - h, width: w, height: h),
                         barHeight: h, hasNotch: true)
        }
        let h = NSStatusBar.system.thickness
        let w: CGFloat = 180
        return .init(screen: screen,
                     notchRect: NSRect(x: f.midX - w / 2, y: f.maxY - h, width: w, height: h),
                     barHeight: h, hasNotch: false)
    }
}

/// A window above the menu bar that never steals focus from other apps.
final class NotchPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        ignoresMouseEvents = true
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
