import Foundation

/// Replicates the omnivue server's `InQuietHours` policy
/// (`internal/notify/notify.go`): times are local, the window may cross
/// midnight (22:00→08:00), and a zero-length window is never quiet.
public enum QuietHours {
    public static func inQuietHours(start: String, end: String, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let startMin = parseHHMM(start), let endMin = parseHHMM(end) else { return false }
        let components = calendar.dateComponents([.hour, .minute], from: now)
        let current = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        if startMin == endMin { return false }
        if startMin < endMin {
            return current >= startMin && current < endMin
        }
        return current >= startMin || current < endMin
    }

    private static func parseHHMM(_ string: String) -> Int? {
        let parts = string.split(separator: ":")
        guard parts.count == 2,
              let hours = Int(parts[0]),
              let minutes = Int(parts[1]),
              (0..<24).contains(hours),
              (0..<60).contains(minutes) else {
            return nil
        }
        return hours * 60 + minutes
    }
}
