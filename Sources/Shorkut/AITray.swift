import AppKit
import SwiftUI
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// State for the chat tray.
final class AITrayModel: ObservableObject {
    @Published var assistant: AIAssistant = AIPrefs.lastAssistant {
        didSet { AIPrefs.lastAssistant = assistant }
    }
    @Published var text = ""
    @Published var focusTick = 0
    var close: () -> Void = {}

    var canSend: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func send() {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        AIHandoff.ask(assistant, q)
        text = ""
        close()
    }

    func openApp() {
        AIHandoff.open(assistant)
        close()
    }
}

/// Borderless floating panel that takes keyboard input without activating Shorkut.
final class AITrayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) } // esc
}

/// Spotlight-style chat tray: type a question, it opens in Claude or ChatGPT on your own plan.
final class AITrayController: NSObject, NSWindowDelegate {
    static let shared = AITrayController()
    let model = AITrayModel()

    private lazy var panel: AITrayPanel = {
        let p = AITrayPanel(
            contentRect: NSRect(x: 0, y: 0, width: 680, height: 160),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered, defer: false)
        p.isFloatingPanel = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.isMovableByWindowBackground = true
        p.hidesOnDeactivate = false
        p.delegate = self
        let host = NSHostingController(rootView: AITrayView(model: model))
        host.sizingOptions = [.preferredContentSize]
        p.contentViewController = host
        return p
    }()

    private override init() {
        super.init()
        model.close = { [weak self] in self?.hide() }
    }

    var isVisible: Bool { panel.isVisible }

    func show(_ assistant: AIAssistant? = nil) {
        if let assistant { model.assistant = assistant }
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        if let vf = screen?.visibleFrame, let view = panel.contentViewController?.view {
            view.layoutSubtreeIfNeeded()
            let size = view.fittingSize
            panel.setContentSize(size)
            panel.setFrameOrigin(NSPoint(x: vf.midX - size.width / 2, y: vf.maxY - vf.height * 0.28 - size.height))
        }
        panel.makeKeyAndOrderFront(nil)
        model.focusTick += 1
    }

    func toggle() { isVisible ? hide() : show() }
    func hide() { panel.orderOut(nil) }
    func windowDidResignKey(_ notification: Notification) { hide() }
}

struct AITrayView: View {
    @ObservedObject var model: AITrayModel
    @FocusState private var focused: Bool
    @Namespace private var segment

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                AISwitcher(selection: $model.assistant, namespace: segment)
                Spacer()
                Button(action: model.openApp) {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(.quaternary))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Open \(model.assistant.name)")
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField("Ask \(model.assistant.name)", text: $model.text, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 18))
                    .lineLimit(1...8)
                    .focused($focused)
                    .onSubmit(model.send)
                    .padding(.vertical, 9)

                Button(action: model.send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(model.canSend ? AnyShapeStyle(AIStyle.brand(model.assistant)) : AnyShapeStyle(.quaternary)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(!model.canSend)
                .animation(.easeOut(duration: 0.15), value: model.canSend)
            }
            .padding(.leading, 18)
            .padding(.trailing, 7)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.quaternary.opacity(0.6)))

            Text("Opens in \(model.assistant.name) · uses your own plan   ↩ send   ⌘1 / ⌘2 switch   esc close")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
        .padding(16)
        .frame(width: 680)
        .modifier(AIGlassBackground())
        .background(shortcuts)
        .onChange(of: model.focusTick) { _ in focused = true }
        .onAppear { focused = true }
    }

    /// Hidden buttons for keyboard shortcuts.
    private var shortcuts: some View {
        ZStack {
            Button("") { withAnimation { model.assistant = .claude } }.keyboardShortcut("1", modifiers: .command)
            Button("") { withAnimation { model.assistant = .chatgpt } }.keyboardShortcut("2", modifiers: .command)
            Button("") { model.openApp() }.keyboardShortcut(.return, modifiers: .command)
        }
        .opacity(0)
        .allowsHitTesting(false)
    }
}

/// Claude / ChatGPT segmented switcher with logos and a sliding highlight.
struct AISwitcher: View {
    @Binding var selection: AIAssistant
    var namespace: Namespace.ID

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AIAssistant.allCases) { a in
                let selected = a == selection
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) { selection = a }
                } label: {
                    HStack(spacing: 6) {
                        Image(nsImage: AIStyle.logo(a))
                            .resizable()
                            .renderingMode(.template)
                            .frame(width: 16, height: 16)
                            .foregroundStyle(selected ? Color.white : AIStyle.logoTint(a))
                        Text(a.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(selected ? Color.white : Color.secondary)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background {
                        if selected {
                            Capsule().fill(AIStyle.brand(a)).matchedGeometryEffect(id: "seg", in: namespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(.quaternary.opacity(0.6)))
    }
}

/// Liquid Glass on macOS 26+, frosted material before that.
struct AIGlassBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: .rect(cornerRadius: 28))
        } else {
            content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
    }
}
