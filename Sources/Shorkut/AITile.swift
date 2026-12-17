import AppKit
import Combine
import SwiftUI
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// The AI tile: a small card Shorkut draws on the desktop (not a macOS widget) with
/// one-click Claude, Claude Duet, ChatGPT and ChatGPT Dots. Managed in Settings ▸ Tiles.
final class AITileController: ObservableObject {
    static let shared = AITileController()

    private enum Key {
        static let shown = "tiles.ai.shown"
        static let locked = "tiles.ai.locked"
        static let origin = "tiles.ai.origin"
    }

    @Published var isShown: Bool {
        didSet { UserDefaults.standard.set(isShown, forKey: Key.shown); applyPreference() }
    }
    @Published var isLocked: Bool {
        didSet { UserDefaults.standard.set(isLocked, forKey: Key.locked); window?.isMovableByWindowBackground = !isLocked }
    }

    private var window: AITileWindow?
    private var screenObserver: Any?

    private init() {
        UserDefaults.standard.register(defaults: [Key.shown: true, Key.locked: false])
        isShown = UserDefaults.standard.bool(forKey: Key.shown)
        isLocked = UserDefaults.standard.bool(forKey: Key.locked)
    }

    /// Shows or hides the tile to match the setting.
    func applyPreference() {
        if isShown {
            if window == nil {
                let w = AITileWindow(controller: self)
                w.setFrameOrigin(savedOrigin(for: w.frame.size) ?? defaultOrigin(for: w.frame.size))
                window = w
                screenObserver = NotificationCenter.default.addObserver(
                    forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
                ) { [weak self] _ in self?.keepOnScreen() }
            }
            window?.orderFront(nil)
        } else {
            window?.orderOut(nil)
            window = nil
            if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
            screenObserver = nil
        }
    }

    func resetPosition() {
        UserDefaults.standard.removeObject(forKey: Key.origin)
        if let w = window { w.setFrameOrigin(defaultOrigin(for: w.frame.size)) }
    }

    func saveOrigin(_ p: NSPoint) {
        UserDefaults.standard.set(NSStringFromPoint(p), forKey: Key.origin)
    }

    private func keepOnScreen() {
        guard let w = window else { return }
        w.setFrameOrigin(clamped(w.frame.origin, size: w.frame.size))
    }

    private func savedOrigin(for size: NSSize) -> NSPoint? {
        guard let s = UserDefaults.standard.string(forKey: Key.origin) else { return nil }
        return clamped(NSPointFromString(s), size: size)
    }

    /// Top-left of the main screen, below the menu bar.
    private func defaultOrigin(for size: NSSize) -> NSPoint {
        let vf = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: vf.minX + 24, y: vf.maxY - size.height - 24)
    }

    /// A saved spot can be off-screen after a display was unplugged; pull it back.
    private func clamped(_ p: NSPoint, size: NSSize) -> NSPoint {
        let screens = NSScreen.screens.map(\.visibleFrame)
        if screens.contains(where: { $0.intersects(NSRect(origin: p, size: size)) }) { return p }
        return defaultOrigin(for: size)
    }
}

/// Borderless panel just above the desktop icons and below normal windows, on every Space.
final class AITileWindow: NSPanel, NSWindowDelegate {
    private weak var controller: AITileController?

    init(controller: AITileController) {
        self.controller = controller
        let host = FirstClickHostingView(rootView: AITileView(controller: controller))
        let size = host.fittingSize
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isMovableByWindowBackground = !controller.isLocked
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        // Above Finder's desktop-icon layer (so clicks land on the tile) but below app windows.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        host.frame = NSRect(origin: .zero, size: size)
        contentView = host
        delegate = self
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func windowDidMove(_ notification: Notification) { controller?.saveOrigin(frame.origin) }
}

/// Lets the first click on the tile press a button instead of just focusing the window.
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct AITileView: View {
    @ObservedObject var controller: AITileController

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("AI")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    AITileButton(title: "Claude", icon: .app(.claude)) { AIHandoff.open(.claude) }
                    AITileButton(title: "Claude Duet", icon: .agent(.claude)) { AIHandoff.agent(.claude) }
                }
                GridRow {
                    AITileButton(title: "ChatGPT", icon: .app(.chatgpt)) { AIHandoff.open(.chatgpt) }
                    AITileButton(title: "ChatGPT Dots", icon: .agent(.chatgpt)) { AIHandoff.agent(.chatgpt) }
                }
            }
        }
        .padding(12)
        .frame(width: 320)
        .modifier(AITileBackground())
        .contextMenu {
            Toggle("Lock Position", isOn: $controller.isLocked)
            Button("Hide AI Tile") { controller.isShown = false }
            Divider()
            Button("Tiles…") { (NSApp.delegate as? AppDelegate)?.showSettings(tab: .tiles) }
        }
    }
}

struct AITileButton: View {
    enum Icon { case app(AIAssistant), agent(AIAssistant) }
    let title: String
    let icon: Icon
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                iconView.frame(width: 26, height: 26)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 40)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.primary.opacity(hovering ? 0.12 : 0.05)))
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .help(title)
    }

    @ViewBuilder private var iconView: some View {
        switch icon {
        case .app(let a):
            if let app = AIHandoff.installed(a) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)).resizable().interpolation(.high)
            } else {
                logoSquare(a, fill: AIStyle.brand(a), tint: .white)
            }
        case .agent(let a):
            logoSquare(a, fill: AIStyle.container(a), tint: a == .claude ? AIStyle.brand(a) : AIStyle.onContainer(a))
        }
    }

    private func logoSquare(_ a: AIAssistant, fill: Color, tint: Color) -> some View {
        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
            .fill(fill)
            .padding(1.5)
            .overlay(Image(nsImage: AIStyle.logo(a)).resizable().renderingMode(.template)
                .scaledToFit().padding(6).foregroundStyle(tint))
    }
}

/// Liquid Glass on macOS 26+, frosted material before that.
struct AITileBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: .rect(cornerRadius: 18))
        } else {
            content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }
}

/// "Show AI Tile" checkmark item in Shorkut's menu bar menu.
struct AITileMenuItem: View {
    @ObservedObject private var controller = AITileController.shared
    var body: some View { Toggle("Show AI Tile", isOn: $controller.isShown) }
}

/// Settings ▸ Tiles: turn desktop tiles on and off.
struct TilesTab: View {
    @ObservedObject private var controller = AITileController.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Tiles are small cards Shorkut keeps on your desktop, under your windows. Drag a tile to move it; right-click it for options.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    HStack(spacing: -6) {
                        ForEach(AIAssistant.allCases) { a in
                            Group {
                                if let app = AIHandoff.installed(a) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)).resizable()
                                } else {
                                    Image(nsImage: AIStyle.logo(a)).resizable().renderingMode(.template)
                                        .foregroundStyle(AIStyle.brand(a))
                                }
                            }
                            .frame(width: 28, height: 28)
                        }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text("AI").font(.system(size: 13, weight: .semibold))
                        Text("Claude, Claude Duet, ChatGPT, ChatGPT Dots")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $controller.isShown).toggleStyle(.switch).labelsHidden()
                }
                HStack(spacing: 16) {
                    Toggle("Lock position", isOn: $controller.isLocked)
                    Button("Reset position") { controller.resetPosition() }
                }
                .font(.system(size: 12))
                .disabled(!controller.isShown)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.quaternary.opacity(0.35)))

            Spacer()
        }
    }
}
