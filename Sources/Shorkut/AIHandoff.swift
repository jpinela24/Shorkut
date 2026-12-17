import AppKit
import Carbon.HIToolbox
import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// AI page preferences (UserDefaults).
enum AIPrefs {
    private static let d = UserDefaults.standard
    static var lastAssistant: AIAssistant {
        get { AIAssistant(rawValue: d.string(forKey: "ai.lastAssistant") ?? "") ?? .claude }
        set { d.set(newValue.rawValue, forKey: "ai.lastAssistant") }
    }
    static func target(_ a: AIAssistant) -> AIOpenTarget {
        AIOpenTarget(rawValue: d.string(forKey: "ai.target.\(a.rawValue)") ?? "") ?? .app
    }
    static func setTarget(_ t: AIOpenTarget, for a: AIAssistant) { d.set(t.rawValue, forKey: "ai.target.\(a.rawValue)") }
}

/// Performs AI routing decisions (from ShorkutCore's `AIRouting`) with NSWorkspace.
enum AIHandoff {
    static func installed(_ a: AIAssistant) -> (bundleID: String, url: URL)? {
        for id in a.appBundleIDs {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return (id, url) }
        }
        return nil
    }

    static func ask(_ a: AIAssistant, _ question: String) {
        let pb = NSPasteboard.general   // also copied, in case the app doesn't fill it in
        pb.clearContents()
        pb.setString(question, forType: .string)
        perform(AIRouting.ask(a, question: question, target: AIPrefs.target(a), installedBundleID: installed(a)?.bundleID))
    }

    static func open(_ a: AIAssistant) {
        perform(AIRouting.open(a, target: AIPrefs.target(a), installedBundleID: installed(a)?.bundleID))
    }

    static func agent(_ a: AIAssistant) {
        perform(AIRouting.agent(a, target: AIPrefs.target(a), installedBundleID: installed(a)?.bundleID))
    }

    private static func perform(_ action: AIAction) {
        switch action {
        case .openURL(let s):
            if let url = URL(string: s) { NSWorkspace.shared.open(url) }
        case .launchApp(let id):
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
        }
    }
}

/// Logos and colours for the AI page and tray.
enum AIStyle {
    static func logo(_ a: AIAssistant) -> NSImage {
        let img = Bundle.main.image(forResource: a.logoResource)
            ?? NSImage(systemSymbolName: "sparkle", accessibilityDescription: nil) ?? NSImage()
        img.isTemplate = true
        return img
    }
    static func brand(_ a: AIAssistant) -> Color { Color(nsColor: rgb(a.brandHex)) }
    /// Claude's spark stays orange; ChatGPT's knot is near-black / near-white.
    static func logoTint(_ a: AIAssistant) -> Color {
        a == .claude ? brand(a) : Color(nsColor: dynamic(0x1F1E1C, 0xF2F0EB))
    }
    static func rgb(_ h: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255,
                blue: CGFloat(h & 0xFF) / 255, alpha: 1)
    }
    static func dynamic(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { ap in ap.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? rgb(dark) : rgb(light) }
    }
}

/// System-wide ⌥⇧Space for the chat tray (Carbon hot key: no Accessibility permission needed).
final class AIHotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let me = Unmanaged<AIHotKey>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { me.action() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handlerRef)
        let id = EventHotKeyID(signature: OSType(0x5348_4149), id: 1) // "SHAI"
        RegisterEventHotKey(UInt32(kVK_Space), UInt32(optionKey | shiftKey), id, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }
}

/// Renders the Claude / ChatGPT app icons into the widget's container for the AI widget.
/// Uses its own folder: WidgetIconRenderer prunes anything in ShorkutWidgetIcons that
/// isn't a shortcut.
enum AIIconExporter {
    static let folderName = "ShorkutAIIcons"

    static func export(into containerAppSupport: URL) {
        let dir = containerAppSupport.appendingPathComponent(folderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for a in AIAssistant.allCases {
            let dest = dir.appendingPathComponent("\(a.rawValue).png")
            if let app = AIHandoff.installed(a),
               let png = NSWorkspace.shared.icon(forFile: app.url.path).pngData(pixelSize: 96) {
                try? png.write(to: dest, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: dest)
            }
        }
    }
}
