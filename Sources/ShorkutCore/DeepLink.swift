import Foundation

/// Parses Shorkut's custom URL scheme. A widget (or Shortcuts.app, Raycast, a
/// Stream Deck, etc.) opens one of these URLs; the main app resolves it to an
/// action and performs it. Kept pure so the parsing is unit-tested without AppKit.
///
/// Supported forms:
///   shorkut://run/<shortcut-uuid>
///   shorkut://ask              chat tray, last-used assistant
///   shorkut://ask/<assistant>  chat tray on claude | chatgpt
///   shorkut://open/<assistant> open the Claude / ChatGPT app (or website)
///   shorkut://agent/<assistant> open Claude Duet / ChatGPT Dots
///   shorkut://settings[/<tab>]  open Settings (general | shortcuts | import | run | ai)
public enum DeepLink: Equatable {
    case run(UUID)
    case ask(AIAssistant?)
    case openAI(AIAssistant)
    case agent(AIAssistant)
    case settings(String?)

    public static let scheme = "shorkut"

    public static func parse(_ url: URL) -> DeepLink? {
        guard url.scheme?.lowercased() == scheme else { return nil }

        switch url.host?.lowercased() {
        case "run":
            // Path is "/<uuid>"; strip the leading slash(es).
            let idString = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard let id = UUID(uuidString: idString) else { return nil }
            return .run(id)
        case "ask":
            let name = firstPathComponent(url)
            if name.isEmpty { return .ask(nil) }
            guard let a = AIAssistant(rawValue: name) else { return nil }
            return .ask(a)
        case "open":
            return AIAssistant(rawValue: firstPathComponent(url)).map { .openAI($0) }
        case "agent":
            return AIAssistant(rawValue: firstPathComponent(url)).map { .agent($0) }
        case "settings":
            let tab = firstPathComponent(url)
            return .settings(tab.isEmpty ? nil : tab)
        default:
            return nil
        }
    }

    private static func firstPathComponent(_ url: URL) -> String {
        url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
    }

    public static func askURLString(for assistant: AIAssistant?) -> String {
        "\(scheme)://ask" + (assistant.map { "/\($0.rawValue)" } ?? "")
    }
    public static func openURLString(for assistant: AIAssistant) -> String { "\(scheme)://open/\(assistant.rawValue)" }
    public static func agentURLString(for assistant: AIAssistant) -> String { "\(scheme)://agent/\(assistant.rawValue)" }

    /// Builds the canonical run URL for a shortcut id.
    public static func runURLString(for id: UUID) -> String {
        "\(scheme)://run/\(id.uuidString)"
    }
}
