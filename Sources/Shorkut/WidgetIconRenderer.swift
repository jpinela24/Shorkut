import AppKit
#if canImport(ShorkutCore)
import ShorkutCore
#endif

/// Renders each shortcut's icon to a small PNG in the widget's container so the
/// sandboxed widget can display real app icons (which it can't fetch itself).
/// App-side only — uses AppKit/NSWorkspace, which the widget sandbox forbids.
enum WidgetIconRenderer {
    /// Pixel size of each rendered icon (@2x of a ~20pt row icon).
    private static let pixelSize = 44

    /// Writes one PNG per shortcut into `<containerAppSupport>/ShorkutWidgetIcons/`,
    /// and prunes PNGs for shortcuts that no longer exist.
    static func renderIcons(for shortcuts: [ScriptShortcut], into containerAppSupport: URL) {
        let iconsDir = containerAppSupport.appendingPathComponent(WidgetContainer.iconsDirectoryName, isDirectory: true)
        try? FileManager.default.createDirectory(at: iconsDir, withIntermediateDirectories: true)

        var keep = Set<String>()
        for shortcut in shortcuts {
            let name = WidgetContainer.iconFilename(for: shortcut.id)
            keep.insert(name)
            if let data = icon(for: shortcut).pngData(pixelSize: pixelSize) {
                try? data.write(to: iconsDir.appendingPathComponent(name))
            }
        }

        // Prune stale icons for removed shortcuts.
        if let existing = try? FileManager.default.contentsOfDirectory(atPath: iconsDir.path) {
            for file in existing where file.hasSuffix(".png") && !keep.contains(file) {
                try? FileManager.default.removeItem(at: iconsDir.appendingPathComponent(file))
            }
        }
    }

    private static func icon(for shortcut: ScriptShortcut) -> NSImage {
        if let symbol = shortcut.customIcon {
            let color = shortcut.customColorHex.flatMap { NSColor(hex: $0) }
                ?? (shortcut.kind == .webpage ? .systemBlue : .systemGreen)
            return tintedSymbol(symbol, color: color)
        }
        switch shortcut.kind {
        case .app where FileManager.default.fileExists(atPath: shortcut.scriptPath):
            return NSWorkspace.shared.icon(forFile: shortcut.scriptPath)
        case .webpage:
            return tintedSymbol("link.circle.fill", color: .systemBlue)
        default:
            return tintedSymbol("chevron.right.circle.fill", color: .systemGreen)
        }
    }

    private static func tintedSymbol(_ name: String, color: NSColor) -> NSImage {
        let base = NSImage(systemSymbolName: name, accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: "app.fill", accessibilityDescription: nil)
            ?? NSImage()
        let config = NSImage.SymbolConfiguration(pointSize: 22, weight: .regular)
            .applying(.init(paletteColors: [color]))
        let img = base.withSymbolConfiguration(config) ?? base
        img.isTemplate = false
        return img
    }
}

private extension NSColor {
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.replacingOccurrences(of: "#", with: "")
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(
            srgbRed: CGFloat((v >> 16) & 0xFF) / 255,
            green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255,
            alpha: 1
        )
    }
}

private extension NSImage {
    /// Draws the image into a square RGBA bitmap and returns PNG data.
    func pngData(pixelSize: Int) -> Data? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixelSize, pixelsHigh: pixelSize,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return nil }
        rep.size = NSSize(width: pixelSize, height: pixelSize)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let rect = NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
        draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
        NSGraphicsContext.restoreGraphicsState()

        return rep.representation(using: .png, properties: [:])
    }
}
