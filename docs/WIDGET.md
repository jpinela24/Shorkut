# Shorkut WidgetKit widget (experimental)

This branch (`feature/widgetkit`) adds a native macOS **desktop/Notification Center
widget** alongside the existing floating tile. It does **not** replace the tile —
everything you had still works.

## How it works

- The app writes a small, read-only **snapshot** of your shortcuts (id, label,
  kind, section — no script paths) into a shared **App Group** container whenever
  they change, and calls `WidgetCenter.reloadAllTimelines()`.
- The widget reads that snapshot and renders your shortcuts, grouped by section.
- Tapping a shortcut opens `shorkut://run/<id>`, which the app handles by running
  that shortcut through your chosen terminal — exactly like clicking it in the
  tile. (Widgets are sandboxed and can't run scripts themselves; this is the
  supported model.)

The deep-link handler also works on its own: `open "shorkut://run/<uuid>"` from
Terminal, Shortcuts.app, Raycast, a Stream Deck, etc. will run that shortcut.

## Building it

The widget requires Xcode (a widget extension can't be produced by the plain
`swiftc` build). The project is generated from `project.yml` with
[XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
brew install xcodegen      # once
xcodegen generate          # creates Shorkut.xcodeproj (git-ignored)
open Shorkut.xcodeproj
```

## One-time signing setup (needs your Apple ID)

App Groups must be provisioned by a real signing team, which only you can do:

1. In Xcode, select the **Shorkut** target → **Signing & Capabilities** → set
   **Team** to your Apple ID. Repeat for the **ShorkutWidget** target.
2. Both targets already declare the App Group `group.com.local.shorkut`
   (see `xcode/*.entitlements`). If Xcode complains the group isn't registered,
   click **+ Capability → App Groups** and make sure that identifier is checked
   on both targets. (If your team requires a unique group id, change it in the
   two entitlements files **and** in `AppGroup.identifier` in
   `Sources/ShorkutCore/WidgetSharing.swift`.)
3. Build & **Run** the **Shorkut** scheme once. This registers the widget with
   the system.
4. Right-click the desktop → **Edit Widgets** (or open Notification Center),
   find **Shorkut**, and place the widget.

Until step 1 is done you can still compile-check without signing:

```bash
xcodebuild -project Shorkut.xcodeproj -scheme Shorkut \
  -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

## Rolling back

This is all on the `feature/widgetkit` branch. To discard it entirely:

```bash
git checkout main            # your original tile-only app, untouched
git branch -D feature/widgetkit
```

## Known limitations

- **Tap opens the app.** A widget tap deep-links into Shorkut, which then runs
  the shortcut — so you'll see the app briefly activate. Widgets cannot run a
  shell script or drive Terminal in-place (they're sandboxed).
- **App Group needs signing.** Without a Development Team set, the widget builds
  but can't read the app's snapshot at runtime, so it shows the empty state.
- The widget shows shortcut **labels and kinds only** — never script contents or
  paths (those stay out of the widget sandbox by design).
