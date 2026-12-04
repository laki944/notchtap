<p align="center"><img src="Resources/AppIcon.png" width="128" alt="NotchTap icon"></p>

# NotchTap

<p align="center"><a href="https://github.com/laki944/notchtap/releases/latest"><img src="https://img.shields.io/github/v/release/laki944/notchtap?label=Download%20for%20macOS&logo=apple&logoColor=white&color=2EA043&style=for-the-badge" alt="Download NotchTap for macOS"></a>
  <a href="https://ko-fi.com/laki944"><img src="https://img.shields.io/badge/Ko--fi-Support%20NotchTap-FF5E5B?logo=ko-fi&logoColor=white&style=for-the-badge" alt="Support NotchTap on Ko-fi"></a></p>

A pomodoro timer that lives around your MacBook's notch, with little animated **scenarios** that turn focus time into something you build.

Hover the notch for a moment (a ring fills up around it) or press **⌃⌥Space**, pick a focus length, and get back to work. The panel never steals focus from the app you're using. When the time is up you get a notification and a 5‑minute break.

![Choosing a scenario](screenshots/00-picker.png)

## Scenarios

| | Scenario | What a session earns |
|---|---|---|
| 🛣 | **Road Builder** | 1 minute of focus = 1 meter of road. A worker digs, an excavator scoops, a truck dumps gravel and a roller lays asphalt. On the break the crew heads to a burger place. Pick a preset route or plan your own. |
| 🌳 | **Forest** | Every session grows a tree (oak, pine, maple or cherry) that is added to your forest. Bigger sessions grow bigger trees. |
| 🩺 | **Surgeon** | Every session is one operation: prep, operate, stitch. Four operations make a shift. Coffee on the break. |
| 🚀 | **Rocket** | The session length picks the destination: 5 min to the Moon, 10 to Venus, 15 to Mars, 25 to Jupiter (landing on Europa), 45 to Saturn (landing on Titan). Watch the flight with live altitude and speed, then explore the surface on the break. Land on all five to complete the Grand Tour. |
| 🐾 | **Pets** | Your pet naps in its basket while you focus, and the window turns from day to night as the session runs. Then it's playtime, and on the break the family plays in the yard: fetch, butterfly chasing, garden hops. Four sessions make your pet a best friend, and a new friend joins (dog, then cat, then bunny). |
| 🌾 | **Farm** | A farm through the seasons. Each session you sow, water and harvest; longer sessions plant more rows. Four harvests make a season: spring carrots, summer sunflowers, autumn pumpkins, winter cabbages, each with its own weather. On the break the farmer sits on the tractor with a glass of lemonade. |

| | |
|---|---|
| ![Road Builder](screenshots/1-road-2-focus.png) | ![Forest](screenshots/2-forest-2-focus.png) |
| ![Surgeon](screenshots/3-doctor-2-focus.png) | ![Rocket](screenshots/4-rocket-2-focus.png) |
| ![Touchdown on Mars](screenshots/4-rocket-3-done.png) | ![Rocket break on Mars](screenshots/4-rocket-4-break.png) |
| ![Pets](screenshots/5-pets-2-focus.png) | ![Pets in the yard](screenshots/5-pets-4-break.png) |
| ![Farm](screenshots/6-farm-2-focus.png) | ![Lemonade on the tractor](screenshots/6-farm-4-break.png) |

More in [screenshots/](screenshots).

Switch scenarios from the pill next to the notch. The **•••** button in the top-right of the panel (or a right-click anywhere on it) opens the menu with every option, including **Save screenshot** (saves the panel to `~/Pictures/NotchTap` and copies it to the clipboard), links to this repo and to [Ko-fi](https://ko-fi.com/laki944), and **Quit NotchTap**. The same menu is on the menu bar icon, but macOS hides that icon behind the notch when the menu bar is full.

**Updates.** The top of the menu shows the version you're running. NotchTap checks GitHub Releases on launch and twice a day; when a new version is out you get a notification and an **Update to …** item in the menu. One click downloads the release, replaces the app and restarts it, keeping your progress. Use **Check for updates…** to check by hand.

While a session runs, a small animated icon and the countdown sit on either side of the notch. Move the mouse onto any other part of the menu bar and they tuck away, so the menu bar items underneath stay visible.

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

### Art tools

All art is drawn in code. These render it offscreen (no screen recording needed); run the debug binary so your real progress isn't touched:

```bash
swift build
.build/debug/NotchTap --gallery screenshots   # one PNG per scenario and phase
.build/debug/NotchTap --logo Resources         # app icon and DMG background
.build/debug/NotchTap --snapshot /tmp/snaps    # contact sheets and motion strips for reviewing art
```

Pushing a tag like `v0.3.0` runs the GitHub Actions workflow, which builds the DMG and attaches it to a release.

## Project layout

```
Sources/NotchTap/
  Engine/      notch panel, timer, phases, notifications, shared UI, drawing helpers
  Engine/Art.swift  drawing toolkit: gradients, glows, smooth shapes, IK limbs, keyframes
  Scenarios/   one folder per scenario (Road, Forest, Doctor, Rocket, Pets, Farm)
  App/         menu bar item, global hotkey, dialogs, snapshot/gallery/logo tools
Resources/     app icon and DMG background (generated by --logo)
screenshots/   README images (generated by --gallery)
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
