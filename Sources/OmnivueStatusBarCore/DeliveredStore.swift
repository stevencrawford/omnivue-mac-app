import Foundation

/// Remembers which notifications the status bar app has already surfaced so a
/// reconnecting SSE stream never re-delivers the same one. Bounded to the most
/// recent entries.
public final class DeliveredStore {
    private let defaults: UserDefaults
    private static let key = "omnivue-delivered-notifications"
    private static let capacity = 200

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func contains(_ id: String) -> Bool {
        (defaults.stringArray(forKey: Self.key) ?? []).contains(id)
    }

    public func insert(_ id: String) {
        var seen = defaults.stringArray(forKey: Self.key) ?? []
        seen.removeAll { $0 == id }
        seen.append(id)
        if seen.count > Self.capacity {
            seen.removeFirst(seen.count - Self.capacity)
        }
        defaults.set(seen, forKey: Self.key)
    }
}
