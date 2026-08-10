import Foundation

/// Builds the omnivue SPA deep links that the menu bar app opens in the
/// browser. The frontend uses a hash router; a session deep link is
/// `http://127.0.0.1:<port>/#/session/<url-encoded-id>`.
public enum DeepLink {
    public static func sessionURL(baseURL: URL, sessionID: String) -> URL? {
        let base = URL(string: baseURL.absoluteString.hasSuffix("/") ? baseURL.absoluteString : baseURL.absoluteString + "/")!
        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return nil }
        var unreserved = CharacterSet.alphanumerics
        unreserved.insert(charactersIn: "-._~")
        let encoded = sessionID.addingPercentEncoding(withAllowedCharacters: unreserved) ?? sessionID
        components.percentEncodedFragment = "/session/\(encoded)"
        return components.url
    }

    public static func homeURL(baseURL: URL) -> URL {
        baseURL
    }
}
