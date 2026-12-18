import Foundation
import CoreGraphics

/// Pure geometry for the desktop tiles, kept free of AppKit so it can be unit-tested.
/// Coordinates follow AppKit: the origin is the window's BOTTOM-left, y grows upward.
public enum TileGeometry {
    /// A tile must show at least this much (in points, in both directions) on some
    /// screen to count as reachable. 1px of overlap isn't enough to grab and drag.
    public static let minVisible: CGFloat = 48

    /// The window's top-left corner for a frame origin and height.
    public static func topLeft(ofOrigin origin: CGPoint, height: CGFloat) -> CGPoint {
        CGPoint(x: origin.x, y: origin.y + height)
    }

    /// The frame origin (bottom-left) that puts a window of `height` at `topLeft`.
    public static func origin(topLeft: CGPoint, height: CGFloat) -> CGPoint {
        CGPoint(x: topLeft.x, y: topLeft.y - height)
    }

    /// True if `rect` shows at least `minVisible` points in both directions on any screen.
    public static func isMeaningfullyVisible(_ rect: CGRect, onAnyOf screens: [CGRect],
                                             minVisible: CGFloat = TileGeometry.minVisible) -> Bool {
        screens.contains { screen in
            let overlap = screen.intersection(rect)
            return !overlap.isNull && overlap.width >= minVisible && overlap.height >= minVisible
        }
    }

    /// Where to move `moving` so it no longer overlaps `fixed`, or nil if they don't overlap.
    /// Prefers the spot to the right of `fixed`, top-aligned; if that runs off `bounds`, falls
    /// back to just below it. The result is always kept inside `bounds`.
    public static func resolveOverlap(moving: CGRect, fixed: CGRect, within bounds: CGRect,
                                      gap: CGFloat = 16) -> CGPoint? {
        guard moving.intersects(fixed) else { return nil }
        var origin = CGPoint(x: fixed.maxX + gap, y: fixed.maxY - moving.height)
        if origin.x + moving.width > bounds.maxX {
            origin = CGPoint(x: fixed.minX, y: fixed.minY - gap - moving.height)
        }
        origin.x = min(max(origin.x, bounds.minX), max(bounds.minX, bounds.maxX - moving.width))
        origin.y = min(max(origin.y, bounds.minY), max(bounds.minY, bounds.maxY - moving.height))
        return origin
    }
}
