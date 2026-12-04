# NotchTap

A pomodoro timer that lives around your MacBook's notch, with little animated **scenarios** that turn focus time into something you build.

Hover the notch for a moment (a ring fills up around it) or press **⌃⌥Space**, pick a focus length, and get back to work. The panel never steals focus from the app you're using. When the time is up you get a notification and a 5‑minute break.

## Scenarios

| | Scenario | What a session earns |
|---|---|---|
| 🛣 | **Road Builder** | 1 minute of focus = 1 meter of road. A worker digs, an excavator scoops, a truck dumps gravel and a roller lays asphalt. On the break the crew heads to a burger place. Pick a preset route or plan your own. |
| 🌳 | **Forest** | Every session grows a tree (oak, pine, maple or cherry) that is added to your forest. Bigger sessions grow bigger trees. |
| 🩺 | **Surgeon** | Every session is one operation: prep, operate, stitch. Four operations make a shift. Coffee on the break. |

Switch scenarios from the pill next to the notch. The **•••** button in the top-right of the panel (or a right-click anywhere on it) opens the menu with every option, including **Quit NotchTap**. The same menu is on the menu bar icon, but macOS hides that icon behind the notch when the menu bar is full.

## Install

Download the latest `.dmg` from [Releases](../../releases), open it and drag **NotchTap** to Applications.

The app is not notarized by Apple, so on first launch macOS says *"NotchTap" Not Opened*. Click **Done** (not Move to Trash), then open **System Settings → Privacy & Security**, scroll to **Security** and click **Open Anyway**. You only need to do this once.

Or from Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/NotchTap.app
```

Requires macOS 13 or later. Works best on a Mac with a notch; on other Macs it draws a virtual one at the top of the screen.

## Build from source

No Xcode project needed, just the Swift toolchain (Xcode or the Command Line Tools):

```bash
./build.sh          # builds build/NotchTap.app
./build.sh dmg      # also builds build/NotchTap-<version>.dmg
open build/NotchTap.app
```

Signing, in order of preference:

1. `SIGN_ID="Developer ID Application: …" ./build.sh dmg` (add `NOTARY_PROFILE=…` to notarize)
2. A local self-signed certificate created once with `./make-cert.sh`, so macOS keeps notification permissions between builds
3. Ad-hoc signing otherwise

### Handy flags

```bash
open build/NotchTap.app --args --test   # adds a 10 s session and a 30 s break
open build/NotchTap.app --args --open   # opens the panel on launch
```

Pushing a tag like `v0.3.0` runs the GitHub Actions workflow, which builds the DMG and attaches it to a release.

## Project layout

```
Sources/NotchTap/
  Engine/      notch panel, timer, phases, notifications, shared UI, drawing helpers
  Scenarios/   one folder per scenario (Road, Forest, Doctor)
  App/         menu bar item, global hotkey, dialogs
```

## Adding a scenario

Subclass `Scenario` (see `Engine/Scenario.swift`; its doc comment describes the panel layout) and override what you need:

- `id`, `title`, `emoji`, `tagline`, `drawPreview(in:)` for the picker card
- `begin(seconds:)`, `finish(silent:)`, `abandon()` to track progress (return `true` from `finish` when a bigger goal is reached)
- `drawScene(alpha:)` and `tick(dt:)` for the animation, `drawCompactIcon(in:)` for the collapsed notch
- copy such as `doneTitle()`, `restStatus()`, `nextLabel`

Then add an instance to the list in `App/AppDelegate.swift`. Keep overrides in the class body (not in extensions) so they're dispatched dynamically.

## Contributing

Issues and pull requests are welcome, especially new scenarios.

## License

[MIT](LICENSE)
