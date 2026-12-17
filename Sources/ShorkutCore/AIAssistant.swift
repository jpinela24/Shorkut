import Foundation

/// The AI tile: one-click access to Claude and ChatGPT on the user's own plans.
/// Everything here is pure (no AppKit) so the routing is unit-tested; the app
/// side just executes the returned `AIAction`.
public enum AIAssistant: String, CaseIterable, Codable, Identifiable {
    case claude, chatgpt

    public var id: String { rawValue }
    public var name: String { self == .claude ? "Claude" : "ChatGPT" }
    /// Claude Duet / ChatGPT Dots.
    public var agentName: String { self == .claude ? "Claude Duet" : "ChatGPT Dots" }

    /// Mac apps, in preference order (the new ChatGPT app, then ChatGPT Classic).
    public var appBundleIDs: [String] {
        self == .claude ? ["com.anthropic.claudefordesktop"] : ["com.openai.codex", "com.openai.chat"]
    }

    /// Brand colours as 0xRRGGBB, for both the app and the widget.
    public var brandHex: UInt32 { self == .claude ? 0xD97757 : 0x10A37F }
    public var containerHex: (light: UInt32, dark: UInt32) {
        self == .claude ? (0xF5D9CC, 0x5B2B1C) : (0xC6EADC, 0x0F4635)
    }
    public var onContainerHex: (light: UInt32, dark: UInt32) {
        self == .claude ? (0x3D1508, 0xFFDBCF) : (0x002117, 0xB4F0D8)
    }
    /// Resource name of the logo PNG (a white-on-transparent mask, tinted at draw time).
    public var logoResource: String { self == .claude ? "AILogoClaude" : "AILogoChatGPT" }
}

/// What to do for a tile button. The app performs it with NSWorkspace.
public enum AIAction: Equatable {
    case openURL(String)
    case launchApp(bundleID: String)
}

/// Each button opens the Mac app when it's installed, otherwise the website.
/// `installedBundleID` is the first of `assistant.appBundleIDs` that's installed, if any.
public enum AIRouting {
    public static func open(_ assistant: AIAssistant, installedBundleID: String?) -> AIAction {
        if let bundle = installedBundleID { return .launchApp(bundleID: bundle) }
        return .openURL(assistant == .claude ? "https://claude.ai/new" : "https://chatgpt.com/")
    }

    /// Claude Duet lives inside the Claude app (claude.ai/duet); ChatGPT Dots is on the web.
    public static func agent(_ assistant: AIAssistant, installedBundleID: String?) -> AIAction {
        switch assistant {
        case .claude:
            return .openURL(installedBundleID != nil ? "claude://claude.ai/duet" : "https://claude.ai/duet")
        case .chatgpt:
            return .openURL("https://chatgpt.com/dots")
        }
    }
}
