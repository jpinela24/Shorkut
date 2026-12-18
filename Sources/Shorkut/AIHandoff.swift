import AppKit
import SwiftUI
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// Opens Claude / ChatGPT for the AI tile, using the routing decisions in ShorkutCore.
enum AIHandoff {
    static func installed(_ a: AIAssistant) -> (bundleID: String, url: URL)? {
        for id in a.appBundleIDs {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return (id, url) }
        }
        return nil
    }

    static func open(_ a: AIAssistant) {
        perform(AIRouting.open(a, installedBundleID: installed(a)?.bundleID), name: a.name)
    }
    static func agent(_ a: AIAssistant) {
        perform(AIRouting.agent(a, installedBundleID: installed(a)?.bundleID), name: a.agentName)
    }

    /// Runs the action and tells the user if it couldn't be done, instead of doing nothing.
    private static func perform(_ action: AIAction, name: String) {
        switch action {
        case .openURL(let s):
            guard let url = URL(string: s), NSWorkspace.shared.open(url) else {
                fail(name, "macOS couldn't open \(s).")
                return
            }
        case .launchApp(let id):
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
                fail(name, "The app (\(id)) isn't installed any more.")
                return
            }
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                guard let error else { return }
                DispatchQueue.main.async { fail(name, error.localizedDescription) }
            }
        }
    }

    private static func fail(_ name: String, _ detail: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Couldn't open \(name)"
        alert.informativeText = detail
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

/// Logos and colours for the AI tile.
enum AIStyle {
    static func logo(_ a: AIAssistant) -> NSImage {
        let img = Bundle.main.image(forResource: a.logoResource)
            ?? NSImage(systemSymbolName: "sparkle", accessibilityDescription: nil) ?? NSImage()
        img.isTemplate = true
        return img
    }
    static func brand(_ a: AIAssistant) -> Color { Color(nsColor: rgb(a.brandHex)) }
    static func container(_ a: AIAssistant) -> Color { Color(nsColor: dynamic(a.containerHex.light, a.containerHex.dark)) }
    static func onContainer(_ a: AIAssistant) -> Color { Color(nsColor: dynamic(a.onContainerHex.light, a.onContainerHex.dark)) }
    static func rgb(_ h: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255,
                blue: CGFloat(h & 0xFF) / 255, alpha: 1)
    }
    static func dynamic(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { ap in ap.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? rgb(dark) : rgb(light) }
    }
}
