import AppKit
import SwiftUI
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// Settings ▸ AI: quick access to Claude and ChatGPT on your own plans (no API keys).
struct AITab: View {
    @State private var targets: [AIAssistant: AIOpenTarget] =
        Dictionary(uniqueKeysWithValues: AIAssistant.allCases.map { ($0, AIPrefs.target($0)) })

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button {
                    AITrayController.shared.show()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "bubble.left.fill")
                            .overlay(Image(systemName: "sparkle").font(.system(size: 7, weight: .bold))
                                .foregroundStyle(.white).offset(y: -1))
                        Text("Ask AI…").font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Text("⌥⇧Space").font(.system(size: 12, design: .rounded)).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.quaternary.opacity(0.7)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ForEach(AIAssistant.allCases) { a in
                    assistantCard(a)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Ask types a question and opens a new chat with it filled in, using your own Claude / ChatGPT plan. Nothing is sent until you press send there.")
                    Text("Desktop widget: right-click the desktop ▸ Edit Widgets ▸ Shorkut ▸ AI.")
                    Text("Links for other tools: shorkut://ask, shorkut://ask/claude, shorkut://open/chatgpt, shorkut://agent/claude")
                        .textSelection(.enabled)
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
        }
    }

    private func assistantCard(_ a: AIAssistant) -> some View {
        let app = AIHandoff.installed(a)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                if let app {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                        .resizable().frame(width: 28, height: 28)
                } else {
                    Image(nsImage: AIStyle.logo(a)).resizable().renderingMode(.template)
                        .foregroundStyle(AIStyle.logoTint(a)).frame(width: 22, height: 22).padding(3)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(a.name).font(.system(size: 13, weight: .semibold))
                    Text(app == nil ? "App not installed, opens the website" : "Mac app")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("", selection: Binding(
                    get: { targets[a] ?? .app },
                    set: { targets[a] = $0; AIPrefs.setTarget($0, for: a) }
                )) {
                    Text("App").tag(AIOpenTarget.app)
                    Text("Browser").tag(AIOpenTarget.browser)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .disabled(app == nil)
            }
            HStack(spacing: 8) {
                pill("Ask", systemImage: "sparkle", tint: AIStyle.brand(a)) { AITrayController.shared.show(a) }
                pill("Open", systemImage: "arrow.up.right", tint: nil) { AIHandoff.open(a) }
                pill(a.agentName, systemImage: a == .claude ? "person.2.fill" : "circle.grid.2x2.fill", tint: nil) { AIHandoff.agent(a) }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.quaternary.opacity(0.35)))
    }

    private func pill(_ title: String, systemImage: String, tint: Color?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint == nil ? Color.primary : Color.white)
                .padding(.horizontal, 12)
                .frame(height: 26)
                .background(Capsule().fill(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.quaternary)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
