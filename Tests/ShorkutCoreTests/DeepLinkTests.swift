import XCTest
@testable import ShorkutCore

final class DeepLinkTests: XCTestCase {
    private let id = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!

    func testParsesRunURL() {
        let url = URL(string: "shorkut://run/11111111-2222-3333-4444-555555555555")!
        XCTAssertEqual(DeepLink.parse(url), .run(id))
    }

    func testHostIsCaseInsensitive() {
        let url = URL(string: "shorkut://RUN/11111111-2222-3333-4444-555555555555")!
        XCTAssertEqual(DeepLink.parse(url), .run(id))
    }

    func testRejectsWrongScheme() {
        XCTAssertNil(DeepLink.parse(URL(string: "https://run/11111111-2222-3333-4444-555555555555")!))
        XCTAssertNil(DeepLink.parse(URL(string: "file:///run/x")!))
    }

    func testRejectsUnknownHost() {
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://delete/11111111-2222-3333-4444-555555555555")!))
    }

    func testRejectsBadUUID() {
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://run/not-a-uuid")!))
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://run/")!))
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://run")!))
    }

    func testRunURLStringRoundTrips() {
        let s = DeepLink.runURLString(for: id)
        XCTAssertEqual(s, "shorkut://run/\(id.uuidString)")
        XCTAssertEqual(DeepLink.parse(URL(string: s)!), .run(id))
    }
}
