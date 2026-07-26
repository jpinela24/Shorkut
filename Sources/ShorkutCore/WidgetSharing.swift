import Foundation

/// Shared identifiers for the app <-> widget App Group container.
public enum AppGroup {
    /// Must match the App Group capability enabled on BOTH the app and the
    /// widget extension in Xcode (Signing & Capabilities).
    public static let identifier = "group.com.local.shorkut"
    public static let snapshotFilename = "widget-snapshot.json"
}

/// A single shortcut as the widget needs to display it — a flattened, read-only
/// projection of `ScriptShortcut` (no script paths or other internals leak into
/// the widget's sandbox).
public struct WidgetShortcut: Codable, Identifiable, Equatable {
    public let id: UUID
    public let label: String
    public let kind: String        // ShortcutKind rawValue: script/app/webpage
    public let sectionName: String

    public init(id: UUID, label: String, kind: String, sectionName: String) {
        self.id = id
        self.label = label
        self.kind = kind
        self.sectionName = sectionName
    }
}

/// The full payload the app publishes for the widget to render.
public struct WidgetSnapshot: Codable, Equatable {
    public var shortcuts: [WidgetShortcut]

    public init(shortcuts: [WidgetShortcut]) {
        self.shortcuts = shortcuts
    }

    /// Shortcuts grouped by section, preserving first-appearance order of both
    /// sections and shortcuts — so the widget mirrors the app's ordering.
    public func grouped() -> [(section: String, shortcuts: [WidgetShortcut])] {
        var order: [String] = []
        var buckets: [String: [WidgetShortcut]] = [:]
        for s in shortcuts {
            if buckets[s.sectionName] == nil { order.append(s.sectionName) }
            buckets[s.sectionName, default: []].append(s)
        }
        return order.map { ($0, buckets[$0] ?? []) }
    }
}

/// Reads/writes the widget snapshot in the App Group container. Pure I/O over an
/// injected container URL, so it's unit-testable with a temp directory.
public enum WidgetSnapshotStore {

    /// Projects full app state down to the widget snapshot.
    public static func snapshot(from state: PersistentState) -> WidgetSnapshot {
        let sectionNames = Dictionary(uniqueKeysWithValues: state.sections.map { ($0.id, $0.name) })
        let items = state.shortcuts.map { shortcut in
            WidgetShortcut(
                id: shortcut.id,
                label: shortcut.label,
                kind: shortcut.kind.rawValue,
                sectionName: sectionNames[shortcut.sectionId] ?? "General"
            )
        }
        return WidgetSnapshot(shortcuts: items)
    }

    private static func fileURL(in container: URL) -> URL {
        container.appendingPathComponent(AppGroup.snapshotFilename)
    }

    @discardableResult
    public static func write(_ snapshot: WidgetSnapshot, to container: URL, fileManager: FileManager = .default) -> Bool {
        do {
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: fileURL(in: container), options: .atomic)
            return true
        } catch {
            return false
        }
    }

    public static func read(from container: URL, fileManager: FileManager = .default) -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: fileURL(in: container)) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
