import XCTest
@testable import ShorkutCore

final class AIRoutingTests: XCTestCase {
    func testAskDeepLinks() {
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://ask")!), .ask(nil))
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://ask/claude")!), .ask(.claude))
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://ASK/ChatGPT")!), .ask(.chatgpt))
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://ask/gemini")!))
    }

    func testOpenAndAgentDeepLinks() {
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://open/claude")!), .openAI(.claude))
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://agent/chatgpt")!), .agent(.chatgpt))
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://open")!))
        XCTAssertNil(DeepLink.parse(URL(string: "shorkut://agent/x")!))
    }

    func testSettingsDeepLink() {
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://settings")!), .settings(nil))
        XCTAssertEqual(DeepLink.parse(URL(string: "shorkut://settings/AI")!), .settings("ai"))
    }

    func testURLBuildersRoundTrip() {
        for a in AIAssistant.allCases {
            XCTAssertEqual(DeepLink.parse(URL(string: DeepLink.askURLString(for: a))!), .ask(a))
            XCTAssertEqual(DeepLink.parse(URL(string: DeepLink.openURLString(for: a))!), .openAI(a))
            XCTAssertEqual(DeepLink.parse(URL(string: DeepLink.agentURLString(for: a))!), .agent(a))
        }
        XCTAssertEqual(DeepLink.parse(URL(string: DeepLink.askURLString(for: nil))!), .ask(nil))
    }

    func testAskInAppsPrefillsWithoutSending() {
        XCTAssertEqual(AIRouting.ask(.claude, question: "a&b c?", target: .app, installedBundleID: "com.anthropic.claudefordesktop"),
                       .openURL("claude://claude.ai/new?q=a%26b%20c%3F"))
        XCTAssertEqual(AIRouting.ask(.chatgpt, question: "hi", target: .app, installedBundleID: "com.openai.codex"),
                       .openURL("codex://threads/new?prompt=hi"))
        XCTAssertEqual(AIRouting.ask(.chatgpt, question: "hi", target: .app, installedBundleID: "com.openai.chat"),
                       .launchApp(bundleID: "com.openai.chat"))
    }

    func testAskFallsBackToWebsite() {
        XCTAssertEqual(AIRouting.ask(.claude, question: "x", target: .app, installedBundleID: nil),
                       .openURL("https://claude.ai/new?q=x"))
        XCTAssertEqual(AIRouting.ask(.chatgpt, question: "1+1=2", target: .browser, installedBundleID: "com.openai.codex"),
                       .openURL("https://chatgpt.com/?q=1%2B1%3D2"))
    }

    func testOpenAndAgent() {
        XCTAssertEqual(AIRouting.open(.claude, target: .app, installedBundleID: "com.anthropic.claudefordesktop"),
                       .launchApp(bundleID: "com.anthropic.claudefordesktop"))
        XCTAssertEqual(AIRouting.open(.chatgpt, target: .browser, installedBundleID: "com.openai.codex"),
                       .openURL("https://chatgpt.com/"))
        XCTAssertEqual(AIRouting.agent(.claude, target: .app, installedBundleID: "com.anthropic.claudefordesktop"),
                       .openURL("claude://claude.ai/duet"))
        XCTAssertEqual(AIRouting.agent(.claude, target: .browser, installedBundleID: nil),
                       .openURL("https://claude.ai/duet"))
        XCTAssertEqual(AIRouting.agent(.chatgpt, target: .app, installedBundleID: "com.openai.codex"),
                       .openURL("https://chatgpt.com/dots"))
    }
}
