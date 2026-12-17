import SwiftUI
import AppKit
import Combine
// Flat build.sh compile has no module boundary; SPM (swift test) needs the import.
#if canImport(ShorkutCore)
import ShorkutCore
#endif

private let menuBarIcon: NSImage = {
    if let path = Bundle.main.path(forResource: "MenuBarIcon", ofType: "png"),
       let image = NSImage(contentsOfFile: path) {
        image.size = NSSize(width: 15, height: 15)
        image.isTemplate = true
        return image
    }
    return NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil) ?? NSImage()
}()

@main
struct ShorkutApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = ShortcutStore.shared

    var body: some Scene {
        MenuBarExtra {
            Button("Ask AI…") {
                AITrayController.shared.show()
            }
            Button("Open Claude") { AIHandoff.open(.claude) }
            Button("Open Claude Duet") { AIHandoff.agent(.claude) }
            Button("Open ChatGPT") { AIHandoff.open(.chatgpt) }
            Button("Open ChatGPT Dots") { AIHandoff.agent(.chatgpt) }
            Button("AI Settings…") { appDelegate.showSettings(tab: .ai) }

            Divider()

            Button("Settings…") {
                appDelegate.showSettings()
            }
            .keyboardShortcut(",", modifiers: .command)

            Divider()

            Button("Restart Shorkut") {
                appDelegate.restartApp()
            }
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        } label: {
            Image(nsImage: menuBarIcon)
        }
        .menuBarExtraStyle(.menu)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var templateWindow: TemplateGeneratorWindow?
    var settingsWindow: SettingsWindow?
    var scriptEditorWindow: ScriptEditorWindow?
    var customizeWindow: CustomizeShortcutWindow?
    var onboardingWindow: OnboardingWindow?
    private var aiHotKey: AIHotKey?

    func showSettings(tab: SettingsTab) {
        showSettings()
        settingsWindow?.select(tab)
    }

    /// Opening Shorkut again (Spotlight, Dock, Finder) opens the AI chat tray.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        AITrayController.shared.show()
        return false
    }

    func showCustomizeShortcut(for shortcut: ScriptShortcut) {
        let window = CustomizeShortcutWindow(store: ShortcutStore.shared, shortcut: shortcut)
        customizeWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showTemplateGenerator(sectionId: UUID?) {
        let window = TemplateGeneratorWindow(store: ShortcutStore.shared, sectionId: sectionId)
        templateWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showScriptEditor(for shortcut: ScriptShortcut) {
        let window = ScriptEditorWindow(store: ShortcutStore.shared, shortcut: shortcut)
        scriptEditorWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showSettings() {
        if let existing = settingsWindow {
            existing.makeKeyAndOrderFront(nil)
        } else {
            let window = SettingsWindow(store: ShortcutStore.shared, appDelegate: self)
            settingsWindow = window
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    /// `launcher` is injectable so the relaunch handshake can be driven in tests
    /// without actually spawning a process. It must call its completion with the
    /// launched app (or nil) and any error — exactly like NSWorkspace.
    func restartApp(
        launcher: ((@escaping (NSRunningApplication?, Error?) -> Void) -> Void)? = nil
    ) {
        let launch = launcher ?? { completion in
            let appURL = Bundle.main.bundleURL
            let config = NSWorkspace.OpenConfiguration()
            config.createsNewApplicationInstance = true
            config.environment = ["SHORKUT_RESTART": "1"]
            NSWorkspace.shared.openApplication(at: appURL, configuration: config, completionHandler: completion)
        }

        launch { app, error in
            DispatchQueue.main.async {
                switch AppRestart.outcome(launchedAppExists: app != nil, error: error) {
                case .relaunchedTerminateSelf:
                    NSApplication.shared.terminate(nil)
                case .failedKeepRunning:
                    let alert = NSAlert()
                    alert.alertStyle = .warning
                    alert.messageText = "Couldn't restart Shorkut"
                    alert.informativeText = (error?.localizedDescription).map { "\($0)\n\n" } ?? ""
                    alert.informativeText += "The current Shorkut is still running. Quit and reopen it manually if needed."
                    alert.addButton(withTitle: "OK")
                    alert.runModal()
                }
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if ProcessInfo.processInfo.environment["SHORKUT_RESTART"] != "1",
           let bundleId = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
                .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            if let other = others.first {
                other.activate()
                NSApplication.shared.terminate(nil)
                return
            }
        }

        // Make sure the widget has a fresh snapshot on launch.
        ShortcutStore.shared.publishWidgetSnapshot()

        // AI page: ⌥⇧Space opens the chat tray from anywhere.
        aiHotKey = AIHotKey { AITrayController.shared.toggle() }

        NotificationManager.shared.requestAuthorization()
        UpdateChecker.shared.checkForUpdatesIfDue()

        if !OnboardingWindow.hasBeenShown {
            let onboarding = OnboardingWindow(appDelegate: self)
            onboardingWindow = onboarding
            onboarding.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            // A shorkut:// URL is a deep link (from a widget, Shortcuts.app,
            // etc.); anything else is treated as a .shorkut file import. A
            // malformed shorkut:// link is ignored, never mis-routed to import.
            if url.scheme?.lowercased() == DeepLink.scheme {
                switch DeepLink.parse(url) {
                case .run(let id):
                    ShortcutStore.shared.run(byId: id)
                case .ask(let assistant):
                    AITrayController.shared.show(assistant)
                case .openAI(let assistant):
                    AIHandoff.open(assistant)
                case .agent(let assistant):
                    AIHandoff.agent(assistant)
                case .settings(let tab):
                    showSettings(tab: SettingsTab.fromLink(tab) ?? .general)
                case nil:
                    break
                }
            } else {
                ShortcutStore.shared.importShortcuts(from: url)
            }
        }
    }
}
