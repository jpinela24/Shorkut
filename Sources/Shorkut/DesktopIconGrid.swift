import AppKit

/// The snap grid desktop tiles land on when you let go of a drag, so they line up
/// with your desktop icons (the original Shorkut tile's grid).
///
/// Cell size: the size you set in Settings ▸ Tiles (kept under the original keys, so
/// a grid tuned for the old tile carries over), else Finder's own desktop icon
/// settings, read from its preferences without any permission prompt.
enum DesktopIconGrid {
    static let widthKey = "ShorkutGridCellWidth"
    static let heightKey = "ShorkutGridCellHeight"
    static let range: ClosedRange<CGFloat> = 50...160

    /// Reads Finder's desktop icon-view settings and derives the grid cell size:
    /// horizontal pitch = icon + spacing; vertical adds the label when it sits below.
    static func finderMetrics() -> (width: CGFloat, height: CGFloat)? {
        guard let settings = CFPreferencesCopyAppValue("DesktopViewSettings" as CFString,
                                                       "com.apple.finder" as CFString) as? [String: Any],
              let icon = settings["IconViewSettings"] as? [String: Any] else { return nil }
        let iconSize = (icon["iconSize"] as? NSNumber)?.doubleValue ?? 64
        let gridSpacing = (icon["gridSpacing"] as? NSNumber)?.doubleValue ?? 54
        let textSize = (icon["textSize"] as? NSNumber)?.doubleValue ?? 12
        let labelOnBottom = (icon["labelOnBottom"] as? NSNumber)?.boolValue ?? true
        let labelHeight = labelOnBottom ? textSize + 4 : 0
        return (CGFloat(iconSize + gridSpacing), CGFloat(iconSize + gridSpacing + labelHeight))
    }

    /// Finder lays icons out from the top-right of the screen, so the grid is anchored
    /// there; the result is kept fully on that screen.
    static func snapped(_ origin: NSPoint, size: NSSize, cell: NSSize, on screen: NSScreen) -> NSPoint {
        let vf = screen.visibleFrame
        let dx = ((vf.maxX - origin.x) / cell.width).rounded() * cell.width
        let dy = ((vf.maxY - origin.y) / cell.height).rounded() * cell.height
        let x = min(max(vf.maxX - dx, vf.minX), max(vf.minX, vf.maxX - size.width))
        let y = min(max(vf.maxY - dy, vf.minY), max(vf.minY, vf.maxY - size.height))
        return NSPoint(x: x, y: y)
    }
}
