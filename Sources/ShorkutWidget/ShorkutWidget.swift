import WidgetKit
import SwiftUI
import AppKit
// ShorkutCore is compiled directly into this target (no separate module), so the
// guard skips the import and the types resolve locally — same trick the app uses.
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// Timeline entry carrying the shortcut snapshot published by the app into the
/// App Group container.
struct ShorkutEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct ShorkutProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShorkutEntry {
        ShorkutEntry(date: Date(), snapshot: WidgetSnapshot(shortcuts: []))
    }

    func getSnapshot(in context: Context, completion: @escaping (ShorkutEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ShorkutEntry>) -> Void) {
        // The app pushes updates via WidgetCenter.reloadAllTimelines() whenever
        // shortcuts change, so we don't need a time-based refresh cadence.
        completion(Timeline(entries: [currentEntry()], policy: .never))
    }

    private func currentEntry() -> ShorkutEntry {
        // The app writes the snapshot into this widget's own Application Support
        // directory (its sandbox container), which we can always read.
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let snapshot = dir.flatMap { WidgetSnapshotStore.read(from: $0) } ?? WidgetSnapshot(shortcuts: [])
        return ShorkutEntry(date: Date(), snapshot: snapshot)
    }
}

struct ShorkutWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ShorkutWidget", provider: ShorkutProvider()) { entry in
            ShorkutWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Shorkut")
        .description("Run your Shorkut shortcuts with one click.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct ShorkutWidgetView: View {
    let entry: ShorkutEntry
    @Environment(\.widgetFamily) private var family

    private var maxRows: Int {
        switch family {
        case .systemSmall: return 4
        case .systemMedium: return 5
        default: return 12
        }
    }

    var body: some View {
        if entry.snapshot.shortcuts.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "bolt.slash")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Text("Open Shorkut to add shortcuts")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        } else {
            VStack(alignment: .leading, spacing: family == .systemSmall ? 4 : 6) {
                ForEach(rowsToShow(), id: \.section) { group in
                    if family != .systemSmall {
                        Text(group.section.uppercased())
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(group.shortcuts) { shortcut in
                        shortcutRow(shortcut)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    /// Flattens the grouped snapshot to at most `maxRows` shortcut rows while
    /// keeping section headers for the ones shown.
    private func rowsToShow() -> [(section: String, shortcuts: [WidgetShortcut])] {
        var remaining = maxRows
        var result: [(section: String, shortcuts: [WidgetShortcut])] = []
        for group in entry.snapshot.grouped() where remaining > 0 {
            let take = Array(group.shortcuts.prefix(remaining))
            remaining -= take.count
            if !take.isEmpty { result.append((group.section, take)) }
        }
        return result
    }

    @ViewBuilder
    private func shortcutRow(_ shortcut: WidgetShortcut) -> some View {
        Link(destination: URL(string: DeepLink.runURLString(for: shortcut.id))!) {
            HStack(spacing: 6) {
                iconView(for: shortcut)
                    .frame(width: 15, height: 15)
                Text(shortcut.label)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
    }

    /// Prefers the real icon PNG the app rendered into this widget's container;
    /// falls back to a colored SF Symbol if it isn't there yet.
    @ViewBuilder
    private func iconView(for shortcut: WidgetShortcut) -> some View {
        if let image = loadIcon(shortcut.id) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
        } else {
            Image(systemName: symbol(for: shortcut.kind))
                .font(.system(size: 11))
                .foregroundStyle(color(for: shortcut.kind))
        }
    }

    private func loadIcon(_ id: UUID) -> NSImage? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let url = dir
            .appendingPathComponent(WidgetContainer.iconsDirectoryName)
            .appendingPathComponent(WidgetContainer.iconFilename(for: id))
        return NSImage(contentsOf: url)
    }

    private func symbol(for kind: String) -> String {
        switch kind {
        case "webpage": return "link.circle.fill"
        case "app": return "app.fill"
        default: return "chevron.right.circle.fill"
        }
    }

    private func color(for kind: String) -> Color {
        switch kind {
        case "webpage": return .blue
        case "app": return .purple
        default: return .green
        }
    }
}
