import AppKit
import UserNotifications

/// Updates from GitHub Releases, no Sparkle and no paid developer account needed.
///
/// It asks the GitHub API for the latest release, compares its tag with the running version and,
/// when the user agrees, downloads the release's DMG, copies the new NotchTap.app out of it and
/// swaps it in place of the running app once it quits, then relaunches. Files downloaded by the
/// app itself get no quarantine flag, so the ad-hoc signed update opens without a Gatekeeper prompt.
final class Updater {
    static let repo = "laki944/notchtap"

    struct Release { let version: String; let dmg: URL?; let page: URL }

    /// The newest release, once a check found one newer than this build.
    private(set) var available: Release?
    private(set) var busy = false
    private var timer: Timer?

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }
    /// Only a real .app bundle can replace itself (not the `swift build` binary).
    static var canInstall: Bool { Bundle.main.bundlePath.hasSuffix(".app") && currentVersion != "dev" }

    /// Quiet check shortly after launch, then twice a day.
    func startAutomaticChecks() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in self?.check(userInitiated: false) }
        timer = Timer.scheduledTimer(withTimeInterval: 12 * 3600, repeats: true) { [weak self] _ in self?.check(userInitiated: false) }
    }

    // MARK: Checking

    func check(userInitiated: Bool, then: (() -> Void)? = nil) {
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("NotchTap-Updater", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 20
        URLSession.shared.dataTask(with: req) { [weak self] data, _, error in
            let release = data.flatMap(Self.parse)
            DispatchQueue.main.async {
                guard let self else { return }
                guard let release else {
                    if userInitiated { self.alert("Couldn't check for updates", error?.localizedDescription ?? "GitHub didn't answer. Try again later.") }
                    return
                }
                if Self.isNewer(release.version, than: Self.currentVersion) {
                    let isNew = self.available?.version != release.version
                    self.available = release
                    if userInitiated { self.offerInstall() } else if isNew { self.notify(release) }
                } else {
                    self.available = nil
                    if userInitiated { self.alert("You're up to date", "NotchTap \(Self.currentVersion) is the latest version.") }
                }
                then?()
            }
        }.resume()
    }

    private static func parse(_ data: Data) -> Release? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String,
              let page = (json["html_url"] as? String).flatMap(URL.init(string:)) else { return nil }
        let assets = json["assets"] as? [[String: Any]] ?? []
        let dmg = assets.first { ($0["name"] as? String)?.hasSuffix(".dmg") == true }?["browser_download_url"] as? String
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        return Release(version: version, dmg: dmg.flatMap(URL.init(string:)), page: page)
    }

    static func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }, pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0, y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    private func notify(_ r: Release) {
        let c = UNMutableNotificationContent()
        c.title = "NotchTap \(r.version) is available"
        c.body = "Click to update. You're on \(Self.currentVersion)."
        c.categoryIdentifier = "notchtap.update"
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "notchtap.update", content: c, trigger: nil))
    }

    // MARK: Installing

    /// Asks, then installs the available update (or opens the release page when it can't install itself).
    func offerInstall() {
        guard let r = available, !busy else { return }
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "Update to NotchTap \(r.version)?"
        a.informativeText = "You're on \(Self.currentVersion). NotchTap will download the update, replace itself and restart. Your progress is kept."
        a.addButton(withTitle: Self.canInstall && r.dmg != nil ? "Install and restart" : "Open download page")
        a.addButton(withTitle: "What's new")
        a.addButton(withTitle: "Later")
        switch a.runModal() {
        case .alertFirstButtonReturn:
            if Self.canInstall, r.dmg != nil { install(r) } else { NSWorkspace.shared.open(r.page) }
        case .alertSecondButtonReturn:
            NSWorkspace.shared.open(r.page)
        default: break
        }
    }

    func install(_ r: Release) {
        guard let dmgURL = r.dmg, !busy else { return }
        busy = true
        URLSession.shared.downloadTask(with: dmgURL) { [weak self] tmp, response, error in
            guard let self else { return }
            do {
                guard let tmp, (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw UpdateError(error?.localizedDescription ?? "The download failed.")
                }
                let staged = try Self.stage(dmg: tmp)
                DispatchQueue.main.async { self.relaunch(into: staged) }
            } catch {
                DispatchQueue.main.async {
                    self.busy = false
                    self.alert("Update failed", "\((error as? UpdateError)?.message ?? error.localizedDescription)\n\nYou can download it from GitHub instead.",
                               open: r.page)
                }
            }
        }.resume()
    }

    private struct UpdateError: Error { let message: String; init(_ m: String) { message = m } }

    /// Mounts the DMG, copies NotchTap.app into a temporary folder and unmounts it.
    private static func stage(dmg: URL) throws -> URL {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("NotchTapUpdate-\(UUID().uuidString)", isDirectory: true)
        let mount = work.appendingPathComponent("mnt", isDirectory: true)
        try fm.createDirectory(at: mount, withIntermediateDirectories: true)
        let image = work.appendingPathComponent("update.dmg")
        try fm.moveItem(at: dmg, to: image)
        guard run("/usr/bin/hdiutil", ["attach", image.path, "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path]) else {
            throw UpdateError("Couldn't open the downloaded disk image.")
        }
        defer { _ = run("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }
        let src = mount.appendingPathComponent("NotchTap.app")
        guard fm.fileExists(atPath: src.path) else { throw UpdateError("The disk image has no NotchTap.app.") }
        let staged = work.appendingPathComponent("NotchTap.app")
        guard run("/usr/bin/ditto", [src.path, staged.path]) else { throw UpdateError("Couldn't copy the new version.") }
        _ = run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", staged.path])
        return staged
    }

    @discardableResult
    private static func run(_ tool: String, _ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    /// A small shell script waits for this process to quit, swaps the app bundle
    /// (restoring the old one if the copy fails) and opens the new version.
    private func relaunch(into staged: URL) {
        let target = Bundle.main.bundlePath
        let parent = (target as NSString).deletingLastPathComponent
        guard FileManager.default.isWritableFile(atPath: parent) else {
            busy = false
            alert("Can't replace NotchTap", "NotchTap doesn't have permission to write to \(parent). Download the update from GitHub instead.",
                  open: available?.page)
            return
        }
        let script = """
        while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
        rm -rf "$2.old"
        if mv "$2" "$2.old" && /usr/bin/ditto "$3" "$2"; then
          rm -rf "$2.old"
        else
          rm -rf "$2"; mv "$2.old" "$2"
        fi
        /usr/bin/xattr -dr com.apple.quarantine "$2" 2>/dev/null
        rm -rf "$(dirname "$3")"
        /usr/bin/open "$2"
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", script, "notchtap-update", "\(ProcessInfo.processInfo.processIdentifier)", target, staged.path]
        do { try p.run() } catch {
            busy = false
            alert("Update failed", error.localizedDescription, open: available?.page)
            return
        }
        NSApp.terminate(nil)
    }

    private func alert(_ title: String, _ text: String, open page: URL? = nil) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        if let page {
            a.addButton(withTitle: "Open GitHub")
            a.addButton(withTitle: "Close")
            if a.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(page) }
        } else {
            a.runModal()
        }
    }
}
