import Foundation

public struct SSEEvent: Equatable {
    public let name: String?
    public let data: String

    public init(name: String?, data: String) {
        self.name = name
        self.data = data
    }
}

/// Pure parser for the Server-Sent Events wire format
/// (`event:`/`data:` lines terminated by a blank line).
public enum SSEParser {
    public static func parse(lines: [String]) -> SSEEvent? {
        var event: String?
        var data: String?
        for line in lines {
            if line.hasPrefix("event:") {
                event = String(line.dropFirst("event:".count)).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("data:") {
                data = String(line.dropFirst("data:".count)).trimmingCharacters(in: .whitespaces)
            }
        }
        guard let data else { return nil }
        return SSEEvent(name: event, data: data)
    }
}

/// Consumes `GET /_/events` and surfaces each complete event.
public struct SSEClient {
    public let url: URL
    private let session: URLSession

    public init(url: URL, session: URLSession = .shared) {
        self.url = url
        self.session = session
    }

    public func events() -> AsyncThrowingStream<SSEEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var request = URLRequest(url: url)
                    request.timeoutInterval = 0
                    let (bytes, _) = try await session.bytes(for: request)
                    var buffer: [String] = []
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        if line.isEmpty {
                            if let event = SSEParser.parse(lines: buffer) {
                                continuation.yield(event)
                            }
                            buffer.removeAll(keepingCapacity: true)
                        } else {
                            buffer.append(line)
                        }
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
