import AppKit
import Combine
import Foundation
import OmnivueStatusBarCore

@MainActor
final class AppState: ObservableObject {
    enum ServerState: Equatable {
        case notRunning
        case starting
        case running
        case restarting
        case error(String)
    }

    @Published var serverState: ServerState = .notRunning
    @Published var version: String?
    @Published var pid: Int?
    @Published var sessions: [Session] = []
    @Published var notifications: [NotificationItem] = []
    @Published var notificationSettings: NotificationSettings = NotificationSettings()
    @Published var errorMessage: String?

    let settings: SettingsStore
    let api: APIClient
    let notificationService: NotificationService

    private var pollTask: Task<Void, Never>?
    private var sseTask: Task<Void, Never>?
    private var serverProcess: Process?
    private var notificationSettingsLoaded = false

    init(settings: SettingsStore = .shared, api: APIClient? = nil, notificationService: NotificationService? = nil) {
        self.settings = settings
        self.api = api ?? APIClient(baseURL: settings.baseURL)
        self.notificationService = notificationService ?? NotificationService(api: self.api)
        self.notificationService.attach(self)
        startPolling()
        Task { [weak self] in self?.syncLaunchAtLogin() }
    }

    var activeSessions: [Session] {
        sessions.filter(\.isActive)
    }

    var recentSessions: [Session] {
        Array(sessions
            .sorted { ($0.updatedDate ?? .distantPast) > ($1.updatedDate ?? .distantPast) }
            .prefix(settings.recentCount))
    }

    var unreadCount: Int {
        notifications.filter(\.isUnread).count
    }

    // MARK: - Polling

    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.refreshOnce()
                do {
                    try await Task.sleep(for: .seconds(5))
                } catch {
                    return
                }
            }
        }
    }

    func refreshOnce() async {
        if await api.probe() {
            serverState = .running
            if let status = try? await api.status() {
                version = status.version
                pid = status.pid
            }
            await loadSessions()
            await loadNotifications()
            if !notificationSettingsLoaded {
                if let settings = try? await api.notificationSettings() {
                    notificationSettings = settings
                    notificationService.updateSettings(settings)
                    notificationSettingsLoaded = true
                }
            }
            ensureSSE()
        } else {
            serverState = serverState == .starting || serverState == .restarting ? serverState : .notRunning
            if serverState == .notRunning {
                sessions = []
                notifications = []
                version = nil
                pid = nil
            }
            stopSSE()
        }
    }

    private func loadSessions() async {
        if let list = try? await api.sessions() {
            sessions = list
        }
    }

    private func loadNotifications() async {
        if let list = try? await api.notifications(limit: 50) {
            notifications = list
        }
    }

    // MARK: - Server lifecycle

    func startServer() async {
        guard serverState == .notRunning else { return }
        serverState = .starting
        defer { if serverState == .starting { serverState = .error("Server did not become ready") } }

        guard let binaryURL = ServerProcess.embeddedBinaryURL(in: .main) else {
            serverState = .error("omnivue binary not found in app bundle")
            return
        }
        let launcher = ServerProcess(binaryURL: binaryURL)
        do {
            let process = try launcher.launch(port: settings.port)
            serverProcess = process
        } catch {
            serverState = .error(error.localizedDescription)
            return
        }
        for _ in 0..<40 {
            if await api.probe() {
                await refreshOnce()
                return
            }
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    func restartServer() async {
        serverState = .restarting
        try? await api.restart()
        for _ in 0..<40 {
            if await api.probe() {
                await refreshOnce()
                return
            }
            try? await Task.sleep(for: .milliseconds(250))
        }
        serverState = .error("Restart did not complete")
    }

    func stopServer() async {
        try? await api.shutdown()
    }

    // MARK: - Navigation

    func openHome() {
        open(DeepLink.homeURL(baseURL: settings.baseURL))
    }

    func openSession(_ session: Session) {
        Task {
            try? await api.setActiveView(sessionID: session.id)
        }
        openSessionByID(session.id)
    }

    func openSessionByID(_ sessionID: String) {
        if let url = DeepLink.sessionURL(baseURL: settings.baseURL, sessionID: sessionID) {
            open(url)
        }
    }

    func openNotification(_ notification: NotificationItem) {
        Task {
            if notification.isUnread {
                try? await api.markNotificationsRead(ids: [notification.id])
            }
        }
        if let sessionID = notification.sessionId {
            openSessionByID(sessionID)
        } else {
            openHome()
        }
    }

    func toggleNotifications() async {
        var updated = notificationSettings
        updated.enabled.toggle()
        if updated.enabled {
            _ = await notificationService.requestAuthorization()
        }
        if let saved = try? await api.saveNotificationSettings(updated) {
            notificationSettings = saved
            notificationService.updateSettings(saved)
        }
    }

    private func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    // MARK: - SSE

    private func ensureSSE() {
        guard sseTask == nil else { return }
        sseTask = Task { [weak self] in
            await self?.runSSE()
        }
    }

    private func stopSSE() {
        sseTask?.cancel()
        sseTask = nil
    }

    private func runSSE() async {
        while !Task.isCancelled {
            let client = SSEClient(url: settings.apiURL("_/events"))
            do {
                for try await event in client.events() {
                    await handle(event: event)
                }
            } catch {
                // Dropped connection; reconnect below.
            }
            guard !Task.isCancelled else { return }
            try? await Task.sleep(for: .seconds(2))
        }
        sseTask = nil
    }

    private func handle(event: SSEEvent) async {
        guard let name = event.name else { return }
        switch name {
        case "update", "session-changed":
            await loadSessions()
        case "notification":
            if let notification = try? JSONDecoder().decode(NotificationItem.self, from: Data(event.data.utf8)) {
                notificationService.handleIncoming(notification)
                await loadNotifications()
            }
        case "started":
            pid = extractPID(from: event.data)
        case "reset":
            await refreshOnce()
        default:
            break
        }
    }

    private func extractPID(from json: String) -> Int? {
        struct Payload: Decodable { let pid: Int? }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: Data(json.utf8)) else { return nil }
        return payload.pid
    }
}
