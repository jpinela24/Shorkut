import XCTest
import CoreGraphics
@testable import ShorkutCore

final class TileGeometryTests: XCTestCase {

    // MARK: top-left <-> origin (the stale-position-after-resize bug)

    func testTopLeftAndOriginRoundTrip() {
        let origin = CGPoint(x: 100, y: 300)
        let tl = TileGeometry.topLeft(ofOrigin: origin, height: 200)
        XCTAssertEqual(tl, CGPoint(x: 100, y: 500))
        XCTAssertEqual(TileGeometry.origin(topLeft: tl, height: 200), origin)
    }

    /// The tile grows downward with its top-left fixed, so the saved top-left must not
    /// change when the height does — restoring it at the new height puts the tile where
    /// the user left it. (Saving the bottom-left instead made the top edge jump on relaunch.)
    func testTopLeftIsInvariantWhenTileGrowsDownward() {
        let top = CGPoint(x: 40, y: 800)
        let before = TileGeometry.origin(topLeft: top, height: 200)   // y 600
        let after = TileGeometry.origin(topLeft: top, height: 320)    // y 480: bottom moved down
        XCTAssertEqual(before.y, 600)
        XCTAssertEqual(after.y, 480)
        XCTAssertEqual(TileGeometry.topLeft(ofOrigin: before, height: 200),
                       TileGeometry.topLeft(ofOrigin: after, height: 320))
    }

    func testMigratingLegacyBottomLeftUsesCurrentHeight() {
        // A pre-1.3.1 saved bottom-left (350,350) for a tile that is now 300 tall.
        let tl = TileGeometry.topLeft(ofOrigin: CGPoint(x: 350, y: 350), height: 300)
        XCTAssertEqual(tl, CGPoint(x: 350, y: 650))
        XCTAssertEqual(TileGeometry.origin(topLeft: tl, height: 300), CGPoint(x: 350, y: 350))
    }

    // MARK: visibility rule

    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)

    func testFullyOnScreenIsVisible() {
        XCTAssertTrue(TileGeometry.isMeaningfullyVisible(CGRect(x: 100, y: 100, width: 164, height: 164), onAnyOf: [screen]))
    }

    func testOnePixelOfOverlapIsNotEnough() {
        // Hangs off the right edge leaving only 1px visible.
        let r = CGRect(x: 1439, y: 100, width: 164, height: 164)
        XCTAssertTrue(r.intersects(screen), "plain intersects() would call this on-screen")
        XCTAssertFalse(TileGeometry.isMeaningfullyVisible(r, onAnyOf: [screen]))
    }

    func testBoundaryAtMinVisible() {
        XCTAssertTrue(TileGeometry.isMeaningfullyVisible(CGRect(x: 1440 - 48, y: 100, width: 164, height: 164), onAnyOf: [screen]))
        XCTAssertFalse(TileGeometry.isMeaningfullyVisible(CGRect(x: 1440 - 47, y: 100, width: 164, height: 164), onAnyOf: [screen]))
    }

    func testFullyOffScreenIsNotVisible() {
        XCTAssertFalse(TileGeometry.isMeaningfullyVisible(CGRect(x: 3000, y: 100, width: 164, height: 164), onAnyOf: [screen]))
        XCTAssertFalse(TileGeometry.isMeaningfullyVisible(CGRect(x: 100, y: 100, width: 164, height: 164), onAnyOf: []))
    }

    func testVisibleOnSecondScreen() {
        let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        XCTAssertTrue(TileGeometry.isMeaningfullyVisible(CGRect(x: 2000, y: 200, width: 164, height: 164), onAnyOf: [screen, second]))
    }

    // MARK: overlap resolution (3-column Shortcuts tile growing over the AI tile)

    func testNoOverlapReturnsNil() {
        let fixed = CGRect(x: 24, y: 700, width: 164, height: 164)
        let moving = CGRect(x: 400, y: 700, width: 164, height: 164)
        XCTAssertNil(TileGeometry.resolveOverlap(moving: moving, fixed: fixed, within: screen))
    }

    func testTouchingEdgesIsNotOverlap() {
        let fixed = CGRect(x: 24, y: 700, width: 164, height: 164)
        let moving = CGRect(x: 188, y: 700, width: 164, height: 164)   // shares an edge only
        XCTAssertNil(TileGeometry.resolveOverlap(moving: moving, fixed: fixed, within: screen))
    }

    func testOverlapMovesRightAndTopAligns() {
        let fixed = CGRect(x: 24, y: 700, width: 492, height: 164)      // 3 columns wide
        let moving = CGRect(x: 204, y: 700, width: 164, height: 164)    // AI tile sitting under it
        let o = TileGeometry.resolveOverlap(moving: moving, fixed: fixed, within: screen, gap: 16)
        XCTAssertEqual(o, CGPoint(x: 24 + 492 + 16, y: fixed.maxY - 164))
        XCTAssertFalse(CGRect(origin: o!, size: moving.size).intersects(fixed))
    }

    func testOverlapFallsBelowWhenThereIsNoRoomOnTheRight() {
        let narrow = CGRect(x: 0, y: 0, width: 600, height: 900)
        let fixed = CGRect(x: 24, y: 700, width: 492, height: 164)
        let moving = CGRect(x: 204, y: 700, width: 164, height: 164)
        let o = TileGeometry.resolveOverlap(moving: moving, fixed: fixed, within: narrow, gap: 16)!
        XCTAssertEqual(o, CGPoint(x: 24, y: 700 - 16 - 164))
        XCTAssertFalse(CGRect(origin: o, size: moving.size).intersects(fixed))
    }

    func testResultIsClampedInsideBounds() {
        let fixed = CGRect(x: 24, y: 100, width: 492, height: 164)
        let moving = CGRect(x: 204, y: 100, width: 164, height: 164)
        // Below-fallback would go off the bottom of the screen; it must be pulled back inside.
        let tiny = CGRect(x: 0, y: 0, width: 600, height: 400)
        let o = TileGeometry.resolveOverlap(moving: moving, fixed: fixed, within: tiny)!
        XCTAssertGreaterThanOrEqual(o.y, tiny.minY)
        XCTAssertGreaterThanOrEqual(o.x, tiny.minX)
        XCTAssertLessThanOrEqual(o.x + moving.width, tiny.maxX)
    }
}
