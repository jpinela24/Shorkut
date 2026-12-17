import XCTest
@testable import ShorkutCore

final class AIRoutingTests: XCTestCase {
    func testOpenAndAgentDeepLinks() {
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://open/claude")!), .openAI(.claude))
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://agent/chatgpt")!), .agent(.chatgpt))
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://open")!))
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://agent/x")!))
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://ask/claude")!))
    }

    func testSettingsDeepLink() {
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://settings")!), .settings(nil))
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://settings/Tiles")!), .settings("tiles"))
    }

    func testURLBuildersRoundTrip() {
        for a in AIAssistant.allCases {
            XCTAssertEqual(DeepLink.parse(URL(string: DeepLink.openURLString(for: a))!), .openAI(a))
            XCTAssertEqual(DeepLink.parse(URL(string: DeepLink.agentURLString(for: a))!), .agent(a))
        }
    }

    func testOpenUsesAppWhenInstalledElseWebsite() {
        XCTAssertEqual(AIRouting.open(.claude, installedBundleID: "com.anthropic.claudefordesktop"),
                       .launchApp(bundleID: "com.anthropic.claudefordesktop"))
        XCTAssertEqual(AIRouting.open(.chatgpt, installedBundleID: "com.openai.chat"),
                       .launchApp(bundleID: "com.openai.chat"))
        XCTAssertEqual(AIRouting.open(.claude, installedBundleID: nil), .openURL("https://claude.ai/new"))
        XCTAssertEqual(AIRouting.open(.chatgpt, installedBundleID: nil), .openURL("https://chatgpt.com/"))
    }

    func testAgents() {
        XCTAssertEqual(AIRouting.agent(.claude, installedBundleID: "com.anthropic.claudefordesktop"),
                       .openURL("claude://claude.ai/duet"))
        XCTAssertEqual(AIRouting.agent(.claude, installedBundleID: nil), .openURL("https://claude.ai/duet"))
        XCTAssertEqual(AIRouting.agent(.chatgpt, installedBundleID: "com.openai.codex"),
                       .openURL("https://chatgpt.com/dots"))
    }
}
