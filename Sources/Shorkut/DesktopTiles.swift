import AppKit
import Combine
import SwiftUI
// Flat build.sh compile has no module boundary; SPM (swift test) needs the import.
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// Shorkut's desktop tiles: small dark cards Shorkut draws on the desktop itself (not
/// macOS widgets), just above the desktop icons and below app windows.
///   • Shortcuts — your sections and shortcuts (the original Shorkut tile)
///   • AI        — one-click Claude, Claude Duet, ChatGPT, ChatGPT Dots
/// Managed in Settings ▸ Tiles, the menu bar menu, or by right-clicking a tile.
enum DesktopTileKind: String, CaseIterable, Identifiable {
    case shortcuts, ai
    var id: String { rawValue }
    var title: String { self == .shortcuts ? "Shortcuts" : "AI" }
}

final class TileManager: ObservableObject {
    static let shared = TileManager()

    static let columnWidth: CGFloat = 164
    /// Every tile is at least this tall, so tiles line up as matching squares.
    static let minHeight: CGFloat = 164
    static let maxHeight: CGFloat = 600

    @Published private(set) var shown: Set<DesktopTileKind> = []
    @Published private(set) var locked: Set<DesktopTileKind> = []
    /// Columns of sections in the Shortcuts tile (1–3).
    @Published var shortcutColumns: Int {
        didSet { UserDefaults.standard.set(shortcutColumns, forKey: "tiles.shortcuts.columns"); resize(.shortcuts) }
    }

    private var windows: [DesktopTileKind: DesktopTilePanel] = [:]
    private var cancellables = Set<AnyCancellable>()

    private func key(_ k: DesktopTileKind, _ name: String) -> String { "tiles.\(k.rawValue).\(name)" }

    private init() {
        let d = UserDefaults.standard
        var defaults: [String: Any] = ["tiles.shortcuts.columns": 1]
        for k in DesktopTileKind.allCases {
            defaults["tiles.\(k.rawValue).shown"] = true
            defaults["tiles.\(k.rawValue).locked"] = false
        }
        d.register(defaults: defaults)
        shortcutColumns = max(1, min(3, d.integer(forKey: "tiles.shortcuts.columns")))
        for k in DesktopTileKind.allCases {
            if d.bool(forKey: "tiles.\(k.rawValue).shown") { shown.insert(k) }
            if d.bool(forKey: "tiles.\(k.rawValue).locked") { locked.insert(k) }
        }
        // The Shortcuts tile grows/shrinks with your shortcuts.
        ShortcutStore.shared.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in DispatchQueue.main.async { self?.resize(.shortcuts) } }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.keepAllOnScreen() }
            .store(in: &cancellables)
    }

    // MARK: Settings

    func binding(shown k: DesktopTileKind) -> Binding<Bool> {
        Binding(get: { self.shown.contains(k) }, set: { self.setShown(k, $0) })
    }
    func binding(locked k: DesktopTileKind) -> Binding<Bool> {
        Binding(get: { self.locked.contains(k) }, set: { self.setLocked(k, $0) })
    }

    func setShown(_ k: DesktopTileKind, _ on: Bool) {
        if on { shown.insert(k) } else { shown.remove(k) }
        UserDefaults.standard.set(on, forKey: key(k, "shown"))
        apply(k)
    }

    func setLocked(_ k: DesktopTileKind, _ on: Bool) {
        if on { locked.insert(k) } else { locked.remove(k) }
        UserDefaults.standard.set(on, forKey: key(k, "locked"))
        windows[k]?.isMovableByWindowBackground = !on
    }

    func resetPosition(_ k: DesktopTileKind) {
        UserDefaults.standard.removeObject(forKey: key(k, "origin"))
        if let w = windows[k] { w.setFrameOrigin(defaultOrigin(k, size: w.frame.size)) }
    }

    /// Shows every tile that's turned on (called at launch).
    func applyAll() { DesktopTileKind.allCases.forEach(apply) }

    // MARK: Windows

    private func apply(_ k: DesktopTileKind) {
        if shown.contains(k) {
            if windows[k] == nil {
                let w = DesktopTilePanel(kind: k, content: content(for: k))
                w.isMovableByWindowBackground = !locked.contains(k)
                w.onMove = { [weak self] origin in
                    UserDefaults.standard.set(NSStringFromPoint(origin), forKey: self?.key(k, "origin") ?? "")
                }
                windows[k] = w
                w.fitToContent()
                w.setFrameOrigin(savedOrigin(k, size: w.frame.size) ?? defaultOrigin(k, size: w.frame.size))
            }
            windows[k]?.orderFront(nil)
        } else {
            windows[k]?.orderOut(nil)
            windows[k] = nil
        }
    }

    private func content(for k: DesktopTileKind) -> AnyView {
        switch k {
        case .shortcuts: return AnyView(ShortcutsTileView(store: .shared, tiles: self))
        case .ai: return AnyView(AITileView())
        }
    }

    private func resize(_ k: DesktopTileKind) { windows[k]?.fitToContent() }

    private func keepAllOnScreen() {
        for (k, w) in windows { w.setFrameOrigin(clamped(w.frame.origin, k, size: w.frame.size)) }
    }

    private func savedOrigin(_ k: DesktopTileKind, size: NSSize) -> NSPoint? {
        guard let s = UserDefaults.standard.string(forKey: key(k, "origin")) else { return nil }
        return clamped(NSPointFromString(s), k, size: size)
    }

    /// Top-left of the main screen; the AI tile sits to the right of the Shortcuts tile.
    private func defaultOrigin(_ k: DesktopTileKind, size: NSSize) -> NSPoint {
        let vf = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let x = vf.minX + 24 + (k == .ai ? TileManager.columnWidth * CGFloat(shortcutColumns) + 16 : 0)
        return NSPoint(x: x, y: vf.maxY - size.height - 24)
    }

    /// A saved spot can be off-screen after a display was unplugged; pull it back.
    private func clamped(_ p: NSPoint, _ k: DesktopTileKind, size: NSSize) -> NSPoint {
        let rect = NSRect(origin: p, size: size)
        if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(rect) }) { return p }
        return defaultOrigin(k, size: size)
    }
}

/// Borderless panel at desktop-icon level + 1, on every Space, that never takes focus.
final class DesktopTilePanel: NSPanel, NSWindowDelegate {
    let kind: DesktopTileKind
    var onMove: ((NSPoint) -> Void)?
    private let host: FirstClickHostingView<AnyView>
    private var resizing = false

    init(kind: DesktopTileKind, content: AnyView) {
        self.kind = kind
        host = FirstClickHostingView(rootView: content)
        super.init(contentRect: NSRect(x: 0, y: 0, width: TileManager.columnWidth, height: 100),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        // Above Finder's desktop-icon layer (so clicks land on the tile) but below app windows.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        contentView = host
        delegate = self
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Resize to the content, keeping the top-left corner where it is.
    func fitToContent() {
        let size = host.fittingSize
        guard size.width > 0, size.height > 0, size != frame.size else { return }
        resizing = true
        let top = frame.maxY
        setFrame(NSRect(x: frame.minX, y: top - size.height, width: size.width, height: size.height), display: true)
        resizing = false
    }

    func windowDidMove(_ notification: Notification) {
        if !resizing { onMove?(frame.origin) }
    }
}

/// Lets the first click on a tile press a button instead of just focusing the window.
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// MARK: - Shared tile look (the original Shorkut tile design)

/// Dark rounded card used by every tile.
struct TileCard<Content: View>: View {
    let kind: DesktopTileKind
    var width: CGFloat = TileManager.columnWidth
    @ViewBuilder var content: Content
    @ObservedObject private var tiles = TileManager.shared

    var body: some View {
        content
            .frame(minHeight: TileManager.minHeight - 28, alignment: .topLeading)
            .padding(14)
            .frame(width: width, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(red: 0.11, green: 0.11, blue: 0.12).opacity(0.92))
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .fixedSize(horizontal: false, vertical: true)
            .preferredColorScheme(.dark)
            .contextMenu {
                Toggle("Lock Position", isOn: tiles.binding(locked: kind))
                Button("Hide \(kind.title) Tile") { tiles.setShown(kind, false) }
                Divider()
                Button("Tiles…") { (NSApp.delegate as? AppDelegate)?.showSettings(tab: .tiles) }
            }
    }
}

/// "SECTION ———" header.
struct TileSectionHeader: View {
    let title: String
    var collapsed: Bool? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let collapsed {
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(collapsed ? -90 : 0))
            }
            Text(title.uppercased())
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.secondary)
            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(height: 1)
        }
        .contentShape(Rectangle())
    }
}

/// Icon + label row.
struct TileRow<Icon: View>: View {
    let title: String
    let action: () -> Void
    @ViewBuilder var icon: Icon

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                icon.frame(width: 15, height: 15)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shortcuts tile

struct ShortcutsTileView: View {
    @ObservedObject var store: ShortcutStore
    @ObservedObject var tiles: TileManager

    private var columns: Int { tiles.shortcutColumns }
    private var visibleSections: [ShortcutSection] {
        store.sections.filter { s in store.shortcuts.contains { $0.sectionId == s.id } }
    }
    private func sectionsForColumn(_ col: Int) -> [ShortcutSection] {
        visibleSections.enumerated().filter { $0.offset % columns == col }.map(\.element)
    }

    var body: some View {
        TileCard(kind: .shortcuts, width: TileManager.columnWidth * CGFloat(columns)) {
            // Grows with its content, then scrolls once it reaches the cap.
            ScrollView(showsIndicators: false) {
                if visibleSections.isEmpty {
                    Text("Add shortcuts from the menu bar icon")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                        .frame(minHeight: 130, alignment: .center)
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(0..<columns, id: \.self) { col in
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(sectionsForColumn(col)) { sectionBlock($0) }
                            }
                            .frame(width: TileManager.columnWidth - 28, alignment: .topLeading)
                        }
                    }
                }
            }
            .frame(maxHeight: TileManager.maxHeight - 28)
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                for provider in providers {
                    _ = provider.loadObject(ofClass: URL.self) { url, _ in
                        guard let url else { return }
                        DispatchQueue.main.async { store.handleDroppedFile(at: url) }
                    }
                }
                return true
            }
        }
    }

    private func sectionBlock(_ section: ShortcutSection) -> some View {
        let collapsed = store.collapsedSectionIds.contains(section.id)
        return VStack(alignment: .leading, spacing: 4) {
            Button { store.toggleSectionCollapsed(section.id) } label: {
                TileSectionHeader(title: section.name, collapsed: collapsed)
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Rename Section…") { store.promptToRenameSection(section) }
            }
            if !collapsed {
                ForEach(store.shortcuts.filter { $0.sectionId == section.id }) { shortcut in
                    TileRow(title: shortcut.label, action: { store.run(shortcut) }) {
                        ShortcutIcon(shortcut: shortcut)
                    }
                    .contextMenu {
                        Button("Rename…") { store.promptToRenameShortcut(shortcut) }
                        Button("Remove “\(shortcut.label)”", role: .destructive) { store.promptToRemoveShortcut(shortcut) }
                    }
                }
            }
        }
        .padding(4)
    }
}

// MARK: - AI tile

struct AITileView: View {
    var body: some View {
        TileCard(kind: .ai) {
            VStack(alignment: .leading, spacing: 4) {
                TileSectionHeader(title: "AI")
                ForEach(AIAssistant.allCases) { a in
                    TileRow(title: a.name, action: { AIHandoff.open(a) }) { AITileIcon(assistant: a, agent: false) }
                    TileRow(title: a.agentName, action: { AIHandoff.agent(a) }) { AITileIcon(assistant: a, agent: true) }
                }
            }
            .padding(4)
        }
    }
}

/// Real app icon for Claude / ChatGPT; the logo on a tinted square for Duet / Dots
/// (or when the app isn't installed).
struct AITileIcon: View {
    let assistant: AIAssistant
    let agent: Bool

    var body: some View {
        if !agent, let app = AIHandoff.installed(assistant) {
            Image(nsImage: AppIconCache.shared.icon(forFile: app.url.path)).resizable().scaledToFit()
        } else {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(agent ? AIStyle.container(assistant) : AIStyle.brand(assistant))
                .overlay(Image(nsImage: AIStyle.logo(assistant)).resizable().renderingMode(.template)
                    .scaledToFit().padding(2.5)
                    .foregroundStyle(agent && assistant == .claude ? AIStyle.brand(assistant)
                                     : (agent ? AIStyle.onContainer(assistant) : .white)))
        }
    }
}

// MARK: - Menu bar and Settings

/// "Show … Tile" checkmark items in Shorkut's menu bar menu.
struct TileMenuItems: View {
    @ObservedObject private var tiles = TileManager.shared
    var body: some View {
        ForEach(DesktopTileKind.allCases) { k in
            Toggle("Show \(k.title) Tile", isOn: tiles.binding(shown: k))
        }
    }
}

/// Settings ▸ Tiles.
struct TilesTab: View {
    @ObservedObject private var tiles = TileManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tiles are cards Shorkut keeps on your desktop, under your windows. Drag a tile to move it; right-click it for options.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            tileCard(.shortcuts, subtitle: "Your sections and shortcuts") {
                Picker("Columns", selection: $tiles.shortcutColumns) {
                    Text("1").tag(1); Text("2").tag(2); Text("3").tag(3)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            tileCard(.ai, subtitle: "Claude, Claude Duet, ChatGPT, ChatGPT Dots") { EmptyView() }

            Spacer()
        }
    }

    private func tileCard<Extra: View>(_ k: DesktopTileKind, subtitle: String,
                                       @ViewBuilder extra: () -> Extra) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: k == .shortcuts ? "square.grid.2x2.fill" : "sparkles")
                    .font(.system(size: 16))
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.quaternary))
                VStack(alignment: .leading, spacing: 1) {
                    Text(k.title).font(.system(size: 13, weight: .semibold))
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: tiles.binding(shown: k)).toggleStyle(.switch).labelsHidden()
            }
            HStack(spacing: 16) {
                extra()
                Toggle("Lock position", isOn: tiles.binding(locked: k))
                Button("Reset position") { tiles.resetPosition(k) }
            }
            .font(.system(size: 12))
            .disabled(!tiles.shown.contains(k))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.quaternary.opacity(0.35)))
    }
}
