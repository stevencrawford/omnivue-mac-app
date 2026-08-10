import Foundation

/// App-level preferences persisted under the `omnivue-` key prefix.
public final class SettingsStore {
    public static let shared = SettingsStore()

    private let defaults: UserDefaults
    private static let portKey = "omnivue-port"
    private static let launchAtLoginKey = "omnivue-launch-at-login"
    private static let showUnreadBadgeKey = "omnivue-show-unread-badge"
    private static let recentCountKey = "omnivue-recent-count"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var port: Int {
        get { defaults.object(forKey: Self.portKey) as? Int ?? 6275 }
        set { defaults.set(newValue, forKey: Self.portKey) }
    }

    public var baseURL: URL {
        URL(string: "http://127.0.0.1:\(port)")!
    }

    public func apiURL(_ path: String) -> URL {
        let base = baseURL.absoluteString.hasSuffix("/") ? baseURL.absoluteString : baseURL.absoluteString + "/"
        return URL(string: base + path)!
    }

    public var launchAtLogin: Bool {
        get { defaults.bool(forKey: Self.launchAtLoginKey) }
        set { defaults.set(newValue, forKey: Self.launchAtLoginKey) }
    }

    public var showUnreadBadge: Bool {
        get {
            guard let value = defaults.object(forKey: Self.showUnreadBadgeKey) as? Bool else { return true }
            return value
        }
        set { defaults.set(newValue, forKey: Self.showUnreadBadgeKey) }
    }

    public var recentCount: Int {
        get { defaults.object(forKey: Self.recentCountKey) as? Int ?? 5 }
        set { defaults.set(newValue, forKey: Self.recentCountKey) }
    }
}
