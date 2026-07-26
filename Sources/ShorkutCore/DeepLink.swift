import Foundation

/// Parses Shorkut's custom URL scheme. A widget (or Shortcuts.app, Raycast, a
/// Stream Deck, etc.) opens one of these URLs; the main app resolves it to an
/// action and performs it. Kept pure so the parsing is unit-tested without AppKit.
///
/// Supported form:
///   shorkut://run/<shortcut-uuid>
public enum DeepLink: Equatable {
    case run(UUID)

    public static let scheme = "shorkut"

    public static func parse(_ url: URL) -> DeepLink? {
        guard url.scheme?.lowercased() == scheme else { return nil }

        switch url.host?.lowercased() {
        case "run":
            // Path is "/<uuid>"; strip the leading slash(es).
            let idString = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard let id = UUID(uuidString: idString) else { return nil }
            return .run(id)
        default:
            return nil
        }
    }

    /// Builds the canonical run URL for a shortcut id.
    public static func runURLString(for id: UUID) -> String {
        "\(scheme)://run/\(id.uuidString)"
    }
}
