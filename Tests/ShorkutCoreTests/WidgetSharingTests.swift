import XCTest
@testable import ShorkutCore

final class WidgetSharingTests: XCTestCase {
    private var dir: URL!
    private let fm = FileManager.default

    override func setUpWithError() throws {
        dir = fm.temporaryDirectory.appendingPathComponent("shorkut-widget-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try? fm.removeItem(at: dir) }

    private func state() -> PersistentState {
        let work = ShortcutSection(name: "Work")
        let home = ShortcutSection(name: "Home")
        let s1 = ScriptShortcut(label: "Deploy", scriptPath: "/x/d.sh", sectionId: work.id, kind: .script)
        let s2 = ScriptShortcut(label: "Docs", scriptPath: "https://x.com", sectionId: work.id, kind: .webpage)
        let s3 = ScriptShortcut(label: "Music", scriptPath: "/Applications/Music.app", sectionId: home.id, kind: .app)
        return PersistentState(sections: [work, home], shortcuts: [s1, s2, s3], tiles: [])
    }

    func testSnapshotProjectsLabelsKindsAndSectionNames() {
        let snap = WidgetSnapshotStore.snapshot(from: state())
        XCTAssertEqual(snap.shortcuts.map { $0.label }, ["Deploy", "Docs", "Music"])
        XCTAssertEqual(snap.shortcuts.map { $0.kind }, ["script", "webpage", "app"])
        XCTAssertEqual(snap.shortcuts.map { $0.sectionName }, ["Work", "Work", "Home"])
    }

    func testSnapshotDoesNotLeakScriptPaths() {
        // WidgetShortcut has no scriptPath field — encoding must not contain it.
        let snap = WidgetSnapshotStore.snapshot(from: state())
        let json = String(data: try! JSONEncoder().encode(snap), encoding: .utf8)!
        XCTAssertFalse(json.contains("/x/d.sh"))
        XCTAssertFalse(json.contains("Music.app"))
    }

    func testGroupedPreservesOrder() {
        let snap = WidgetSnapshotStore.snapshot(from: state())
        let grouped = snap.grouped()
        XCTAssertEqual(grouped.map { $0.section }, ["Work", "Home"])
        XCTAssertEqual(grouped.first?.shortcuts.map { $0.label }, ["Deploy", "Docs"])
    }

    func testWriteThenReadRoundTrips() {
        let snap = WidgetSnapshotStore.snapshot(from: state())
        XCTAssertTrue(WidgetSnapshotStore.write(snap, to: dir))
        XCTAssertEqual(WidgetSnapshotStore.read(from: dir), snap)
    }

    func testReadMissingReturnsNil() {
        XCTAssertNil(WidgetSnapshotStore.read(from: dir))
    }
}
