import Foundation

/// The AI page: quick access to Claude and ChatGPT on the user's own plans.
/// Everything here is pure (no AppKit) so the routing is unit-tested; the app
/// side just executes the returned `AIAction`.
public enum AIAssistant: String, CaseIterable, Codable, Identifiable {
    case claude, chatgpt

    public var id: String { rawValue }
    public var name: String { self == .claude ? "Claude" : "ChatGPT" }
    /// Claude Duet / ChatGPT Dots.
    public var agentName: String { self == .claude ? "Claude Duet" : "ChatGPT Dots" }

    /// Mac apps, in preference order. The new ChatGPT app (com.openai.codex) understands
    /// `codex://` links; ChatGPT Classic (com.openai.chat) has no documented link.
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

/// Where an assistant opens: its Mac app (when installed) or the website.
public enum AIOpenTarget: String, CaseIterable, Codable {
    case app, browser
}

/// What to do for an AI request. The app performs it with NSWorkspace.
public enum AIAction: Equatable {
    case openURL(String)
    case launchApp(bundleID: String)
}

public enum AIRouting {
    /// Opens a new chat with `question` filled in (never sent).
    /// `installedBundleID` is the first of `assistant.appBundleIDs` that's installed, if any.
    public static func ask(_ assistant: AIAssistant, question: String,
                           target: AIOpenTarget, installedBundleID: String?) -> AIAction {
        let q = question.addingPercentEncoding(withAllowedCharacters: .aiQueryValue) ?? ""
        if target == .app, let bundle = installedBundleID {
            switch (assistant, bundle) {
            case (.claude, _): return .openURL("claude://claude.ai/new?q=\(q)")
            case (.chatgpt, "com.openai.codex"): return .openURL("codex://threads/new?prompt=\(q)")
            default: return .launchApp(bundleID: bundle) // question is on the clipboard
            }
        }
        return .openURL(assistant == .claude ? "https://claude.ai/new?q=\(q)" : "https://chatgpt.com/?q=\(q)")
    }

    public static func open(_ assistant: AIAssistant, target: AIOpenTarget, installedBundleID: String?) -> AIAction {
        if target == .app, let bundle = installedBundleID { return .launchApp(bundleID: bundle) }
        return .openURL(assistant == .claude ? "https://claude.ai/new" : "https://chatgpt.com/")
    }

    /// Claude Duet lives inside the Claude app (claude.ai/duet); ChatGPT Dots is on the web.
    public static func agent(_ assistant: AIAssistant, target: AIOpenTarget, installedBundleID: String?) -> AIAction {
        switch assistant {
        case .claude:
            return .openURL(target == .app && installedBundleID != nil ? "claude://claude.ai/duet" : "https://claude.ai/duet")
        case .chatgpt:
            return .openURL("https://chatgpt.com/dots")
        }
    }
}

extension CharacterSet {
    /// Safe inside a single query value: no & = + ? #.
    public static let aiQueryValue: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&=+?#")
        return set
    }()
}
