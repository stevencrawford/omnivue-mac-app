import Foundation

/// Server status returned by `GET /_/api/status`.
public struct Status: Codable, Equatable {
    public let version: String
    public let pid: Int?
    public let sources: Int?
    public let sessions: Int?
    public let schemaVersion: Int?

    public init(version: String, pid: Int?, sources: Int?, sessions: Int?, schemaVersion: Int?) {
        self.version = version
        self.pid = pid
        self.sources = sources
        self.sessions = sessions
        self.schemaVersion = schemaVersion
    }
}

/// A unified AI-agent session as returned by `GET /_/api/sessions`.
public struct Session: Codable, Identifiable, Equatable {
    public let id: String
    public let sourceId: String?
    public let parentId: String?
    public let title: String?
    public let repository: String?
    public let branch: String?
    public let agent: String?
    public let model: String?
    public let cost: Double?
    public let directory: String?
    public let status: String?
    public let createdAt: String?
    public let updatedAt: String?
    public let messageCount: Int?
    public let diffFiles: Int?
    public let diffAdditions: Int?
    public let diffDeletions: Int?

    public var isActive: Bool { status == "active" }
    public var updatedDate: Date? { updatedAt.flatMap(Date.rfc3339) }
    public var displayTitle: String {
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "Untitled session" : trimmed
    }
    public var agentLabel: String { agent ?? "unknown" }
}

/// A notification row as returned by `GET /_/api/notifications` and the SSE
/// `notification` event.
public struct NotificationItem: Codable, Identifiable, Equatable {
    public let id: String
    public let sessionId: String?
    public let sourceId: String?
    public let kind: String?
    public let title: String?
    public let preview: String?
    public let severity: String?
    public let payload: String?
    public let createdAt: Int64?
    public let readAt: Int64?

    public var isUnread: Bool { readAt == nil }
    public var displayTitle: String {
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? (kind ?? "Omnivue") : trimmed
    }
}

/// Notification preferences stored by the omnivue server under
/// `notifications.settings`. The status bar app mirrors the server's own
/// classification policy so the user configures once.
public struct NotificationSettings: Codable, Equatable {
    public var enabled: Bool
    public var kinds: [String]?
    public var scope: String?
    public var inAppToast: Bool?
    public var sidebarBadge: Bool?
    public var browserNotify: Bool?
    public var quietHoursEnabled: Bool?
    public var quietHoursStart: String?
    public var quietHoursEnd: String?
    public var autoDismissSec: Int?
    public var excludeActiveView: Bool?
    public var enabledAt: Int64?

    public init() {
        enabled = false
        kinds = nil
        scope = nil
        inAppToast = nil
        sidebarBadge = nil
        browserNotify = nil
        quietHoursEnabled = nil
        quietHoursStart = nil
        quietHoursEnd = nil
        autoDismissSec = nil
        excludeActiveView = nil
        enabledAt = nil
    }

    public var effectiveKinds: [String] {
        kinds ?? ["question", "permission_request", "exit_plan_mode", "task_complete"]
    }
    public var quietEnabled: Bool { quietHoursEnabled ?? false }
    public var quietStart: String { quietHoursStart ?? "22:00" }
    public var quietEnd: String { quietHoursEnd ?? "08:00" }

    /// Whether a notification of the given kind should be surfaced to the user
    /// right now, honoring enabled state, configured kinds, and quiet hours.
    public func shouldDeliver(kind: String, at date: Date = Date()) -> Bool {
        guard enabled, effectiveKinds.contains(kind) else { return false }
        if quietEnabled, QuietHours.inQuietHours(start: quietStart, end: quietEnd, now: date) {
            return false
        }
        return true
    }
}

public enum TimeAgo {
    /// Compact human-relative time, e.g. "3h ago".
    public static func string(from date: Date?, relativeTo now: Date = Date()) -> String {
        guard let date else { return "" }
        let interval = now.timeIntervalSince(date)
        if interval < 60 { return "just now" }
        if interval < 3_600 { return "\(Int(interval / 60))m ago" }
        if interval < 86_400 { return "\(Int(interval / 3_600))h ago" }
        return "\(Int(interval / 86_400))d ago"
    }
}

extension Date {
    /// Parses RFC3339 timestamps as produced by Go's `time.Time` JSON output,
    /// with or without fractional seconds.
    public static func rfc3339(_ string: String) -> Date? {
        let whole = ISO8601DateFormatter()
        whole.formatOptions = [.withInternetDateTime]
        if let date = whole.date(from: string) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: string)
    }
}
