import Foundation

/// Reads the current billing period with the same account's existing ChatGPT login.
public final class CodexSubscriptionBackend: Sendable {
    private let home: URL
    private let session: URLSession

    public init(codexHome: URL) {
        home = codexHome
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 8
        configuration.timeoutIntervalForResource = 10
        session = URLSession(configuration: configuration, delegate: SubscriptionRequestDelegate(), delegateQueue: nil)
    }

    public func read(accountID: String) async -> Date? {
        guard let saved = try? SavedAccountAuth.load(accountID: accountID, home: home),
              let request = Self.request(for: accountID, saved: saved, now: Date()),
              let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.mimeType == "application/json" else { return nil }
        return Self.periodEnd(in: data, workspaceID: request.value(forHTTPHeaderField: "ChatGPT-Account-ID"), now: Date())
    }

    static func request(for accountID: String, saved: Data, now: Date) -> URLRequest? {
        guard SavedAccountAuth.key(in: saved) == accountID,
              let object = try? JSONSerialization.jsonObject(with: saved) as? [String: Any],
              let tokens = object["tokens"] as? [String: Any], let token = tokens["access_token"] as? String,
              let claims = SavedAccountAuth.payload(of: token),
              let expires = claims["exp"] as? Double, expires > now.timeIntervalSince1970,
              let auth = claims["https://api.openai.com/auth"] as? [String: Any],
              let user = (auth["chatgpt_user_id"] ?? auth["user_id"]) as? String, !user.isEmpty,
              let workspace = auth["chatgpt_account_id"] as? String, !workspace.isEmpty,
              user + "::" + workspace == accountID else { return nil }
        var endpoint = URLComponents()
        endpoint.scheme = "https"
        endpoint.host = "chatgpt.com"
        endpoint.path = "/backend-api/subscriptions"
        endpoint.queryItems = [URLQueryItem(name: "account_id", value: workspace)]
        guard let url = endpoint.url else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue(workspace, forHTTPHeaderField: "ChatGPT-Account-ID")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("CodexEyes/1.0", forHTTPHeaderField: "User-Agent")
        return request
    }

    static func periodEnd(in data: Data, workspaceID: String?, now: Date) -> Date? {
        guard data.count <= 65_536, let workspaceID,
              let reply = try? JSONDecoder().decode(SubscriptionReply.self, from: data),
              reply.workspaceID == nil || reply.workspaceID == workspaceID,
              let end = reply.end, end > now else { return nil }
        return end
    }
}

private struct SubscriptionReply: Decodable {
    let workspaceID: String?
    let end: Date?

    private enum CodingKeys: String, CodingKey {
        case workspaceID = "account_id", end = "active_until"
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        workspaceID = try values.decodeIfPresent(String.self, forKey: .workspaceID)
        if let text = try? values.decode(String.self, forKey: .end) {
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = iso.date(from: text) { end = date; return }
            iso.formatOptions = [.withInternetDateTime]
            end = iso.date(from: text)
        } else if let seconds = try? values.decode(Double.self, forKey: .end), seconds.isFinite {
            end = Date(timeIntervalSince1970: seconds)
        } else {
            end = nil
        }
    }
}

private final class SubscriptionRequestDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
