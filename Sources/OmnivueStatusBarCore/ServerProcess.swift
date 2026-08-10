import Foundation

/// Launches the embedded omnivue server as a detached child process. The
/// spawned process is started exactly like the CLI's `spawnNewProcess`
/// (`cmd/root.go`): foreground, no browser, on a fixed port. The child has no
/// controlling terminal, so it survives the status bar app quitting.
public struct ServerProcess {
    public let binaryURL: URL

    public init(binaryURL: URL) {
        self.binaryURL = binaryURL
    }

    @discardableResult
    public func launch(port: Int) throws -> Process {
        let process = Process()
        process.executableURL = binaryURL
        process.arguments = ["--port", "\(port)", "--bind", "localhost", "--no-open", "--foreground"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        return process
    }

    /// Location of the bundled omnivue binary inside the `.app` bundle.
    public static func embeddedBinaryURL(in bundle: Bundle) -> URL? {
        bundle.url(forResource: "omnivue", withExtension: nil) ?? bundle.resourceURL?.appendingPathComponent("omnivue")
    }
}
