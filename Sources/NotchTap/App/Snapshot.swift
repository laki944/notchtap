import AppKit

/// Development tool: renders scenario scenes offscreen into PNG contact sheets,
/// so the art can be reviewed without screen recording.
///
///   .build/debug/NotchTap --snapshot <dir> [scenarioID]
///
/// Run the bare binary (not the .app) so state goes to the "NotchTap" defaults
/// domain instead of the real app's saved progress.
enum Snapshot {
    static let size = NSSize(width: 185 + 2 * EngineView.sideWidth, height: 32 + EngineView.dropHeight)
    static let scale: CGFloat = 2

    static func run(dir: String, only: String?) {
        let road = RoadScenario(), forest = ForestScenario(), doctor = DoctorScenario(), rocket = RocketScenario(), pets = PetsScenario(), farm = FarmScenario()
        let all: [Scenario] = [road, forest, doctor, rocket, pets, farm]
        for s in all where only == nil || s.id == only {
            let view = EngineView(scenarios: all)
            view.frame = NSRect(origin: .zero, size: size)
            view.notchWidth = 185; view.barHeight = 32; view.hasNotch = true
            view.snapshotSetup(phase: .idle, progress: 0, duration: 0)
            view.selectScenario(s.id)
            if s === road { road.startProject(from: "Home", to: "Park", length: 250) }
            if s === pets { UserDefaults.standard.set(3, forKey: "pets.adopted"); UserDefaults.standard.set(1, forKey: "pets.bond") }
            if s === forest {
                forest.forest = (0..<24).map { ForestScenario.Tree(date: 0, minutes: [5, 10, 15, 25, 45][$0 % 5], seed: $0 * 37 + 5) }
                // Growth stages of every species, side by side.
                let stages = [0.03, 0.12, 0.3, 0.55, 1.0]
                let grid = Canvas(frame: NSRect(origin: .zero, size: NSSize(width: size.width, height: 4 * 70))) { b in
                    NSColor(calibratedRed: 0.08, green: 0.13, blue: 0.12, alpha: 1).setFill(); b.fill()
                    for sp in 0..<4 { for (i, p) in stages.enumerated() {
                        let r = NSRect(x: 30 + CGFloat(i) * 110, y: CGFloat(sp) * 70 + 4, width: 42, height: 62)
                        forest.drawTree(in: r, progress: p, seed: sp, alpha: 1)
                    } }
                }
                write(renderAny(grid), to: "\(dir)/forest-trees.png")
            }

            var rows: [NSBitmapImageRep] = []
            func shot(_ phase: Phase, _ progress: Double, warmup: Double = 3) {
                view.snapshotSetup(phase: phase, progress: progress, duration: 1500)
                stride(from: 0, to: warmup, by: 1.0 / 60).forEach { _ in view.snapshotAdvance(1.0 / 60) }
                rows.append(render(view))
            }
            s.begin(seconds: 1500)
            for p in [0.03, 0.3, 0.6, 0.9] { shot(.focus, p) }
            shot(.done, 1, warmup: 0.6)
            for p in [0.06, 0.4, 0.95] { shot(.rest, p) }
            write(sheet(rows), to: "\(dir)/\(s.id).png")

            if s === rocket {
                // every destination: cruise, landing, on the surface, on a break
                var worlds: [NSBitmapImageRep] = []
                for secs in [300.0, 600, 900, 1500, 2700] {
                    rocket.begin(seconds: secs)
                    view.snapshotSetup(phase: .focus, progress: 0.55, duration: secs)
                    stride(from: 0, to: 2, by: 1.0 / 60).forEach { _ in view.snapshotAdvance(1.0 / 60) }
                    worlds.append(render(view))
                    _ = rocket.finish(silent: true)
                    view.snapshotSetup(phase: .rest, progress: 0.5, duration: 300)
                    stride(from: 0, to: 4, by: 1.0 / 60).forEach { _ in view.snapshotAdvance(1.0 / 60) }
                    worlds.append(render(view))
                }
                write(sheet(worlds), to: "\(dir)/rocket-worlds.png")
                s.begin(seconds: 1500)
            }

            // Motion strip: 6 frames, ~1.2 s apart, mid-session (covers one surgery cycle).
            view.snapshotSetup(phase: .focus, progress: 0.5, duration: 1500)
            stride(from: 0, to: 2, by: 1.0 / 60).forEach { _ in view.snapshotAdvance(1.0 / 60) }
            var frames: [NSBitmapImageRep] = []
            for _ in 0..<6 {
                frames.append(render(view))
                (0..<70).forEach { _ in view.snapshotAdvance(1.0 / 60) }
            }
            write(sheet(frames), to: "\(dir)/\(s.id)-motion.png")

            // Collapsed-notch icon (left wing), magnified 4x, a few frames apart.
            var icons: [NSBitmapImageRep] = []
            for _ in 0..<4 {
                let c = Canvas(frame: NSRect(x: 0, y: 0, width: EngineView.wing * 4, height: 32 * 4)) { b in
                    NSColor.black.setFill(); b.fill()
                    let tr = NSAffineTransform(); tr.scale(by: 4); tr.concat()
                    s.drawCompactIcon(in: NSRect(x: 0, y: 0, width: EngineView.wing, height: 32))
                }
                icons.append(renderAny(c))
                (0..<9).forEach { _ in view.snapshotAdvance(1.0 / 60) }
            }
            write(sheet(icons), to: "\(dir)/\(s.id)-icon.png")
        }
    }

    /// One clean PNG per scenario and phase, for the README and release notes.
    ///   .build/debug/NotchTap --gallery <dir>
    static func gallery(dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let road = RoadScenario(), forest = ForestScenario(), doctor = DoctorScenario(), rocket = RocketScenario(), pets = PetsScenario(), farm = FarmScenario()
        let all: [Scenario] = [road, forest, doctor, rocket, pets, farm]
        func makeView() -> EngineView {
            let v = EngineView(scenarios: all)
            v.frame = NSRect(origin: .zero, size: size)
            v.notchWidth = 185; v.barHeight = 32; v.hasNotch = true
            return v
        }
        func warm(_ v: EngineView, _ secs: Double) {
            stride(from: 0, to: secs, by: 1.0 / 60).forEach { _ in v.snapshotAdvance(1.0 / 60) }
        }

        let pv = makeView()
        pv.snapshotPicker()
        warm(pv, 2)
        write(render(pv), to: "\(dir)/00-picker.png")

        for (n, s) in all.enumerated() {
            let v = makeView()
            let prefix = "\(dir)/\(n + 1)-\(s.id)"
            v.snapshotSetup(phase: .idle, progress: 0, duration: 0)
            v.selectScenario(s.id)
            if s === road { road.startProject(from: "Home", to: "Park", length: 250) }
            if s === pets { UserDefaults.standard.set(3, forKey: "pets.adopted"); UserDefaults.standard.set(1, forKey: "pets.bond") }
            if s === forest {
                forest.forest = (0..<24).map { ForestScenario.Tree(date: 0, minutes: [5, 10, 15, 25, 45][$0 % 5], seed: $0 * 37 + 5) }
            }
            let secs: Double = s === rocket ? 900 : 1500
            warm(v, 1)
            write(render(v), to: "\(prefix)-1-idle.png")

            s.begin(seconds: secs)
            v.snapshotSetup(phase: .focus, progress: 0.55, duration: secs)
            warm(v, 3)
            write(render(v), to: "\(prefix)-2-focus.png")

            v.snapshotCollapsed()
            let bar = render(v)
            let crop = bar.cgImage!.cropping(to: CGRect(x: 0, y: 0, width: bar.pixelsWide, height: Int(32 * scale)))!
            write(NSBitmapImageRep(cgImage: crop), to: "\(prefix)-5-notch.png")

            _ = s.finish(silent: true)
            v.snapshotSetup(phase: .done, progress: 1, duration: secs)
            warm(v, 0.8)
            write(render(v), to: "\(prefix)-3-done.png")

            v.snapshotSetup(phase: .rest, progress: 0.4, duration: 300)
            warm(v, 3)
            write(render(v), to: "\(prefix)-4-break.png")
        }
    }

    static func renderAny(_ view: NSView) -> NSBitmapImageRep {
        let sz = view.bounds.size
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(sz.width * scale), pixelsHigh: Int(sz.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = sz
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep
    }

    static func render(_ view: NSView) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep
    }

    /// Stacks frames vertically on a dark "wallpaper" so the panel's edges are visible.
    static func sheet(_ reps: [NSBitmapImageRep]) -> NSBitmapImageRep {
        let gap: CGFloat = 6
        let total = NSSize(width: size.width, height: CGFloat(reps.count) * (size.height + gap))
        let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(total.width * scale), pixelsHigh: Int(total.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        out.size = total
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
        NSColor(calibratedRed: 0.13, green: 0.16, blue: 0.24, alpha: 1).setFill()
        NSRect(origin: .zero, size: total).fill()
        for (i, r) in reps.enumerated() {
            let y = total.height - CGFloat(i + 1) * (size.height + gap)
            r.draw(in: NSRect(x: 0, y: y, width: size.width, height: size.height))
        }
        NSGraphicsContext.restoreGraphicsState()
        return out
    }

    static func write(_ rep: NSBitmapImageRep, to path: String) {
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        print("wrote \(path)")
    }
}

/// Flipped view that draws with a closure (for snapshot sheets).
final class Canvas: NSView {
    let body: (NSRect) -> Void
    init(frame: NSRect, body: @escaping (NSRect) -> Void) { self.body = body; super.init(frame: frame) }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) { body(bounds) }
}
