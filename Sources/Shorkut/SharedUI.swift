import SwiftUI
import AppKit
#if canImport(ShorkutCore)
import ShorkutCore
#endif

// Shared UI helpers used by Settings and the widget-icon renderer. (Previously
// lived in DesktopTileWindow.swift, which was removed with the tile feature.)

extension Color {
    init?(hex: String) {
        var sanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        sanitized = sanitized.replacingOccurrences(of: "#", with: "")
        guard sanitized.count == 6, let value = UInt32(sanitized, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        self = Color(red: r, green: g, blue: b)
    }

    func toHex() -> String {
        let nsColor = NSColor(self).usingColorSpace(.deviceRGB) ?? NSColor(self)
        let r = Int((nsColor.redComponent * 255).rounded())
        let g = Int((nsColor.greenComponent * 255).rounded())
        let b = Int((nsColor.blueComponent * 255).rounded())
        return String(format: "%02X%02X%02X", r, g, b)
    }
}

/// Caches per-path app icons so SwiftUI re-renders don't repeatedly hit
/// NSWorkspace (icon lookup/rendering isn't free, and rows re-render often).
final class AppIconCache {
    static let shared = AppIconCache()
    private var cache: [String: NSImage] = [:]

    func icon(forFile path: String) -> NSImage {
        if let cached = cache[path] { return cached }
        let icon = NSWorkspace.shared.icon(forFile: path)
        cache[path] = icon
        return icon
    }
}

struct ShortcutIcon: View {
    let shortcut: ScriptShortcut

    var body: some View {
        if let customIcon = shortcut.customIcon {
            Image(systemName: customIcon)
                .resizable()
                .scaledToFit()
                .foregroundStyle(shortcut.customColorHex.flatMap(Color.init(hex:)) ?? defaultColor)
        } else {
            switch shortcut.kind {
            case .app where FileManager.default.fileExists(atPath: shortcut.scriptPath):
                Image(nsImage: AppIconCache.shared.icon(forFile: shortcut.scriptPath))
                    .resizable()
                    .scaledToFit()
            case .webpage:
                Image(systemName: "link.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(shortcut.customColorHex.flatMap(Color.init(hex:)) ?? .blue)
            default:
                Image(systemName: "chevron.right.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(shortcut.customColorHex.flatMap(Color.init(hex:)) ?? .green)
            }
        }
    }

    private var defaultColor: Color {
        shortcut.kind == .webpage ? .blue : .green
    }
}
