import WidgetKit
import SwiftUI
import AppKit
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// The AI page's widgets: a Shorkut-style list of Claude / ChatGPT shortcuts, and a
/// one-click "Ask AI" tile. Rows deep-link to shorkut://ask|open|agent/<assistant>.
struct AIEntry: TimelineEntry { let date: Date }

struct AIProvider: TimelineProvider {
    func placeholder(in context: Context) -> AIEntry { AIEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (AIEntry) -> Void) { completion(AIEntry(date: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<AIEntry>) -> Void) {
        // Static content; the app reloads timelines when it refreshes the app icons.
        completion(Timeline(entries: [AIEntry(date: Date())], policy: .never))
    }
}

struct AIWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ShorkutAIWidget", provider: AIProvider()) { _ in
            AIShortcutsView()
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("AI")
        .description("Open Claude, ChatGPT, Claude Duet and ChatGPT Dots, or ask a question.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct AskAIWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ShorkutAskAIWidget", provider: AIProvider()) { _ in
            AskAIView()
                .containerBackground(.fill.tertiary, for: .widget)
                .widgetURL(URL(string: DeepLink.askURLString(for: nil)))
        }
        .configurationDisplayName("Ask AI")
        .description("One click opens the AI chat tray.")
        .supportedFamilies([.systemSmall])
    }
}

/// One row in the AI widget.
struct AIShortcutItem: Identifiable {
    enum Icon { case app(AIAssistant), agent(AIAssistant), ask(AIAssistant) }
    let id: String
    let label: String
    let icon: Icon
    let url: String

    static let open: [AIShortcutItem] = AIAssistant.allCases.flatMap { a in [
        AIShortcutItem(id: a.rawValue, label: a.name, icon: .app(a), url: DeepLink.openURLString(for: a)),
        AIShortcutItem(id: "\(a.rawValue)-agent", label: a.agentName, icon: .agent(a), url: DeepLink.agentURLString(for: a)),
    ] }
    static let ask: [AIShortcutItem] = AIAssistant.allCases.map { a in
        AIShortcutItem(id: "\(a.rawValue)-ask", label: "Ask \(a.name)…", icon: .ask(a), url: DeepLink.askURLString(for: a))
    }
}

/// Same layout as the Shorkut widget on small, roomier on medium and large.
struct AIShortcutsView: View {
    @Environment(\.widgetFamily) private var envFamily
    var familyOverride: WidgetFamily? = nil
    private var family: WidgetFamily { familyOverride ?? envFamily }

    private var columns: Int { family == .systemSmall ? 1 : 2 }
    private var iconSize: CGFloat { family == .systemLarge ? 30 : (family == .systemMedium ? 20 : 15) }
    private var fontSize: CGFloat { family == .systemLarge ? 14 : (family == .systemMedium ? 12 : 11) }
    private var rowSpacing: CGFloat { family == .systemLarge ? 10 : (family == .systemMedium ? 6 : 3) }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 4 : 8) {
            section("Open", AIShortcutItem.open)
            section("Ask", AIShortcutItem.ask)
            Spacer(minLength: 0)
        }
    }

    private func section(_ title: String, _ items: [AIShortcutItem]) -> some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 3 : 5) {
            Text(title.uppercased())
                .font(.system(size: family == .systemLarge ? 10 : 8, weight: .bold))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .leading), count: columns),
                      alignment: .leading, spacing: rowSpacing) {
                ForEach(items) { item in
                    AIWidgetLink(destination: URL(string: item.url)!) {
                        HStack(spacing: family == .systemLarge ? 10 : 6) {
                            AIShortcutIcon(icon: item.icon).frame(width: iconSize, height: iconSize)
                            Text(item.label)
                                .font(.system(size: fontSize, weight: .medium))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                    }
                }
            }
        }
    }
}

/// Real app icon (the app renders it into this widget's container); otherwise the logo
/// in a brand-coloured rounded square. Duet / Dots and Ask get their own marks.
struct AIShortcutIcon: View {
    let icon: AIShortcutItem.Icon
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch icon {
        case .app(let a):
            if let img = appIcon(a) {
                Image(nsImage: img).resizable().interpolation(.high).scaledToFit()
            } else {
                logoSquare(a, filled: true)
            }
        case .agent(let a):
            logoSquare(a, filled: false)
        case .ask(let a):
            GeometryReader { g in
                Image(systemName: "bubble.left.fill")
                    .resizable().scaledToFit()
                    .foregroundStyle(color(a.brandHex))
                    .overlay(Image(systemName: "sparkle")
                        .font(.system(size: g.size.width * 0.38, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(y: -g.size.height * 0.06))
                    .widgetAccentable()
            }
        }
    }

    private func appIcon(_ a: AIAssistant) -> NSImage? {
        #if PREVIEW
        let dir = AIWidgetPreviewSupport.iconsDirectory
        #else
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("ShorkutAIIcons")
        #endif
        return dir.flatMap { NSImage(contentsOf: $0.appendingPathComponent("\(a.rawValue).png")) }
    }

    private func logo(_ a: AIAssistant) -> NSImage {
        let img = Bundle.main.image(forResource: a.logoResource) ?? NSImage()
        img.isTemplate = true
        return img
    }

    private func pick(_ pair: (light: UInt32, dark: UInt32)) -> Color { color(scheme == .dark ? pair.dark : pair.light) }

    private func color(_ hex: UInt32) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255)
    }

    private func logoSquare(_ a: AIAssistant, filled: Bool) -> some View {
        GeometryReader { g in
            RoundedRectangle(cornerRadius: g.size.width * 0.24, style: .continuous)
                .fill(filled ? color(a.brandHex) : pick(a.containerHex))
                .overlay(Image(nsImage: logo(a))
                    .resizable().renderingMode(.template).scaledToFit()
                    .padding(g.size.width * 0.2)
                    .foregroundStyle(filled ? Color.white : (a == .claude ? color(a.brandHex) : pick(a.onContainerHex))))
                .widgetAccentable()
        }
    }
}

/// Chat bubble with an AI sparkle, in the system accent colour.
struct AskAIView: View {
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Image(systemName: "bubble.left.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(Color.accentColor)
                Image(systemName: "sparkle")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .offset(y: -3)
            }
            .widgetAccentable()
            Text("Ask AI").font(.system(size: 15, weight: .bold))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// `Link` in the widget; plain content in the preview renderer (which can't draw links).
struct AIWidgetLink<Label: View>: View {
    let destination: URL
    @ViewBuilder var label: Label
    var body: some View {
        #if PREVIEW
        label
        #else
        Link(destination: destination) { label }
        #endif
    }
}
