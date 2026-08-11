import Foundation

/// Outcome of a `omnivue upgrade --check` run against the embedded binary.
public enum UpdateCheckResult: Equatable {
    case updateAvailable(latest: String, current: String)
    case upToDate(current: String)
    case error(String)
}

/// Outcome of a `omnivue upgrade` run against the embedded binary.
public enum UpgradeResult: Equatable {
    case upgraded(from: String, to: String)
    case message(String)
    case error(String)
}

/// Runs the embedded omnivue binary's `upgrade` sub-command. Checks hit the
/// network but never mutate anything; the flag-less upgrade replaces the
/// binary in place (the CLI backs it up as `.bak`, restores on failure, and
/// re-signs on macOS).
public struct UpgradeClient {
    public let binaryURL: URL

    public init(binaryURL: URL) {
        self.binaryURL = binaryURL
    }

    /// `omnivue upgrade --check` — reports whether a newer release exists
    /// without downloading anything.
    public func check() async -> UpdateCheckResult {
        let (stderr, code) = await run(arguments: ["upgrade", "--check"])
        return Self.parseCheck(stderr: stderr, exitCode: code)
    }

    /// `omnivue upgrade` — downloads the latest release and replaces the
    /// binary in place.
    public func upgrade() async -> UpgradeResult {
        let (stderr, code) = await run(arguments: ["upgrade"])
        return Self.parseUpgrade(stderr: stderr, exitCode: code)
    }

    /// Parses the CLI's `--check` stderr (the upgrade command prints results
    /// there, never stdout). Non-zero exit beats any output parsing.
    static func parseCheck(stderr: String, exitCode: Int32) -> UpdateCheckResult {
        let text = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        if exitCode != 0 {
            return .error(text.isEmpty ? "update check failed" : text)
        }
        if let match = Self.match(text, pattern: #"update available: (v\S+) \(current: (v\S+)\)"#) {
            return .updateAvailable(latest: match[1], current: match[2])
        }
        if let match = Self.match(text, pattern: #"already up to date \((v\S+)\)"#) {
            return .upToDate(current: match[1])
        }
        if text.contains("newer than latest release") {
            if let match = Self.match(text, pattern: #"current version \((v\S+)\) is newer"#) {
                return .upToDate(current: match[1])
            }
            return .upToDate(current: "")
        }
        return .error(text.isEmpty ? "update check failed" : text)
    }

    /// Parses the CLI's `upgrade` stderr.
    static func parseUpgrade(stderr: String, exitCode: Int32) -> UpgradeResult {
        let text = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        if exitCode != 0 {
            return .error(text.isEmpty ? "upgrade failed" : text)
        }
        if let match = Self.match(text, pattern: #"upgraded from (v\S+) to (v\S+)"#) {
            return .upgraded(from: match[1], to: match[2])
        }
        return .message(text.isEmpty ? "already up to date" : text)
    }

    /// Runs the binary with the given arguments off the main thread and
    /// captures its stderr plus termination status. The process output is
    /// tiny, so reading the pipe after `waitUntilExit` cannot deadlock.
    private func run(arguments: [String]) async -> (stderr: String, exitCode: Int32) {
        await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = binaryURL
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            let errorPipe = Pipe()
            process.standardError = errorPipe
            do {
                try process.run()
            } catch {
                return (error.localizedDescription, -1)
            }
            process.waitUntilExit()
            let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let stderr = String(data: data, encoding: .utf8) ?? ""
            return (stderr, process.terminationStatus)
        }.value
    }

    private static func match(_ text: String, pattern: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range) else { return nil }
        return (0..<match.numberOfRanges).compactMap { index in
            guard let range = Range(match.range(at: index), in: text) else { return nil }
            return String(text[range])
        }
    }
}