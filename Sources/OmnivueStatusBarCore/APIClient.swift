import Foundation

/// Thin typed client for the omnivue HTTP API. All endpoints live under
/// `/_/api/` on the local server; no authentication is required.
public struct APIClient {
    public let baseURL: URL
    private let session: URLSession

    public init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    public func status() async throws -> Status {
        try await get("_/api/status")
    }

    /// Mirrors the CLI's server probe (`cmd/root.go`): a server counts as an
    /// Omnivue instance only if it answers 200 with a non-empty version.
    public func probe() async -> Bool {
        do {
            let status: Status = try await status()
            return !status.version.isEmpty
        } catch {
            return false
        }
    }

    public func sessions() async throws -> [Session] {
        try await get("_/api/sessions")
    }

    /// Resume command for a session (`relative` is binary + resume flag).
    public func resumeCommand(sessionID: String) async throws -> ResumeCommand {
        try await get("_/api/sessions/\(sessionID)/resume")
    }

    public func search(query: String, limit: Int = 50) async throws -> [SearchResult] {
        try await get("_/api/search", query: [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ])
    }

    public func notifications(limit: Int = 50, unreadOnly: Bool = false) async throws -> [NotificationItem] {
        var query: [URLQueryItem] = [URLQueryItem(name: "limit", value: "\(limit)")]
        if unreadOnly {
            query.append(URLQueryItem(name: "unreadOnly", value: "true"))
        }
        return try await get("_/api/notifications", query: query)
    }

    public func notificationSettings() async throws -> NotificationSettings {
        try await get("_/api/notifications/settings")
    }

    @discardableResult
    public func saveNotificationSettings(_ settings: NotificationSettings) async throws -> NotificationSettings {
        var request = try makeRequest("_/api/notifications/settings", method: "PUT")
        request.httpBody = try Self.encoder.encode(settings)
        return try await send(request)
    }

    public func markNotificationsRead(ids: [String]) async throws {
        var request = try makeRequest("_/api/notifications/read", method: "POST")
        request.httpBody = try JSONEncoder().encode(["ids": ids])
        try await sendVoid(request)
    }

    public func setActiveView(sessionID: String) async throws {
        var request = try makeRequest("_/api/notifications/active-view", method: "POST")
        request.httpBody = try JSONEncoder().encode(["sessionId": sessionID])
        try await sendVoid(request)
    }

    public func restart() async throws {
        try await sendVoid(makeRequest("_/api/restart", method: "POST"))
    }

    public func shutdown() async throws {
        try await sendVoid(makeRequest("_/api/shutdown", method: "POST"))
    }

    // MARK: - Internals

    private func makeRequest(_ path: String, method: String, query: [URLQueryItem]? = nil) throws -> URLRequest {
        var components = URLComponents(string: baseURL.absoluteString)!
        components.path = "/" + path
        components.queryItems = query
        guard let url = components.url else {
            throw APIClientError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem]? = nil) async throws -> T {
        try await send(makeRequest(path, method: "GET", query: query))
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: request)
        try Self.validate(response, data: data)
        return try Self.decoder.decode(T.self, from: data)
    }

    private func sendVoid(_ request: URLRequest) async throws {
        let (data, response) = try await session.data(for: request)
        try Self.validate(response, data: data)
    }

    private static func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw APIClientError.httpStatus(http.statusCode, message)
        }
    }

    private static let decoder = JSONDecoder()
    private static let encoder = JSONEncoder()
}

public enum APIClientError: Error, LocalizedError, Equatable {
    case invalidURL
    case invalidResponse
    case httpStatus(Int, String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid server URL"
        case .invalidResponse:
            return "Unexpected response from the server"
        case .httpStatus(let code, let message):
            return "HTTP \(code): \(message)"
        }
    }
}
