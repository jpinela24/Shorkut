# Shorkut WidgetKit widget

Shorkut has two desktop surfaces: this native macOS **desktop/Notification Center
widget**, and the optional desktop **tiles** (Shortcuts and AI cards Shorkut draws
itself, managed in Settings ▸ Tiles — see the README). Use either or both; the menu
bar icon is always there.

## How it works

- The app renders a read-only **snapshot** of your shortcuts (id, label, kind,
  section — no script paths) plus a small PNG per shortcut icon, and writes them
  into the **widget's own sandbox container** whenever your shortcuts change, then
  calls `WidgetCenter.reloadAllTimelines()`. (No App Group is used, so this works
  on a free Apple Developer team — see below.)
- The widget reads that snapshot from its container and renders your shortcuts,
  grouped by section, with the real app icons.
- Tapping a shortcut opens `shorkut://run/<id>`, which the app handles by running
  that shortcut through your chosen terminal. (Widgets are sandboxed and can't run
  scripts themselves; this is the supported model.)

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

The build must be signed by a real team so the widget can register with the
system. A **free** Apple ID works — no paid Developer Program, no App Group
(data sharing goes through the widget's own container instead).

1. Add your Apple ID in **Xcode → Settings → Accounts** (once).
2. Select the **Shorkut** target → **Signing & Capabilities** → set **Team** to
   your Apple ID. Repeat for the **ShorkutWidget** target. (`project.yml` also
   has a `DEVELOPMENT_TEAM` field you can pin.)
3. Build & **Run** the **Shorkut** scheme once. This registers the widget.
4. Right-click the desktop → **Edit Widgets** (or open Notification Center),
   find **Shorkut**, and place the **Medium** or **Large** size to see the most
   shortcuts.

Compile-check without signing:

```bash
xcodebuild -project Shorkut.xcodeproj -scheme Shorkut \
  -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

## Known limitations

- **Tap opens the app.** A widget tap deep-links into Shorkut, which then runs
  the shortcut — so you'll see the app briefly activate. Widgets cannot run a
  shell script or drive Terminal in-place (they're sandboxed).
- **Signing needs an Apple ID.** Without a Development Team set, the widget
  builds but won't register/run.
- The widget shows shortcut **labels, kinds, and icons only** — never script contents or
  paths (those stay out of the widget sandbox by design).
