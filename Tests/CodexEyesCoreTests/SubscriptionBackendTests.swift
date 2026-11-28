import XCTest
@testable import CodexEyesCore

final class SubscriptionBackendTests: XCTestCase {
    func testRequestUsesOnlyTheMatchingAccountsValidAccessToken() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let namespace = "https://api.openai.com/auth"
        let claims = ["chatgpt_user_id": "user", "chatgpt_account_id": "workspace"]
        let id = try token([namespace: claims])
        let access = try token([namespace: claims, "exp": now.timeIntervalSince1970 + 3600])
        func snapshot(accessToken: String) throws -> Data {
            try JSONSerialization.data(withJSONObject: ["tokens": ["id_token": id, "access_token": accessToken,
                                                                   "account_id": "workspace"]])
        }
        let data = try snapshot(accessToken: access)
        let request = try XCTUnwrap(CodexSubscriptionBackend.request(for: "user::workspace", saved: data, now: now))
        XCTAssertEqual(request.url?.absoluteString, "https://chatgpt.com/backend-api/subscriptions?account_id=workspace")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer " + access)
        XCTAssertEqual(request.value(forHTTPHeaderField: "ChatGPT-Account-ID"), "workspace")
        XCTAssertNil(CodexSubscriptionBackend.request(for: "someone-else::workspace", saved: data, now: now))
        XCTAssertNil(CodexSubscriptionBackend.request(for: "user::workspace", saved: data, now: now.addingTimeInterval(3600)))
        let wrong = try token([namespace: ["chatgpt_user_id": "someone-else", "chatgpt_account_id": "workspace"],
                               "exp": now.timeIntervalSince1970 + 3600])
        XCTAssertNil(CodexSubscriptionBackend.request(for: "user::workspace", saved: try snapshot(accessToken: wrong), now: now))
    }

    func testResponseOnlyUsesValidDatesForTheRequestedWorkspace() throws {
        let end = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-18T12:00:00Z"))
        let now = end.addingTimeInterval(-3600)
        let response = Data(#"{"active_until":"2026-12-18T12:00:00.000Z","account_id":"workspace"}"#.utf8)
        XCTAssertEqual(CodexSubscriptionBackend.periodEnd(in: response, workspaceID: "workspace", now: now), end)
        XCTAssertNil(CodexSubscriptionBackend.periodEnd(in: response, workspaceID: "other", now: now))
        XCTAssertNil(CodexSubscriptionBackend.periodEnd(in: response, workspaceID: "workspace", now: end))
        let noDate = Data(#"{"active_until":null}"#.utf8)
        XCTAssertNil(CodexSubscriptionBackend.periodEnd(in: noDate, workspaceID: "workspace", now: now))
    }

    private func token(_ payload: [String: Any]) throws -> String {
        let encoded = try JSONSerialization.data(withJSONObject: payload).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "header." + encoded + ".signature"
    }
}
