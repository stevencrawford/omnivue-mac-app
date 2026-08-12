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

    enum UpdateState: Equatable {
        case idle
        case checking
        case updateAvailable(latest: String, current: String)
        case upToDate(current: String)
        case upgrading(latest: String)
        case upgraded(to: String)
        case failed(String)
    }

    @Published var serverState: ServerState = .notRunning
    @Published var version: String?
    @Published var pid: Int?
    @Published var sessions: [Session] = []
    @Published var notifications: [NotificationItem] = []
    @Published var notificationSettings: NotificationSettings = NotificationSettings()
    @Published var errorMessage: String?
    @Published var searchQuery = ""
    @Published var searchResults: [SearchResult] = []
    @Published private(set) var updateState: UpdateState = .idle

    let settings: SettingsStore
    let api: APIClient
    let notificationService: NotificationService

    private var pollTask: Task<Void, Never>?
    private var sseTask: Task<Void, Never>?
    private var serverProcess: Process?
    private var searchTask: Task<Void, Never>?
    private var notificationSettingsLoaded = false

    init(settings: SettingsStore = .shared, api: APIClient? = nil, notificationService: NotificationService? = nil) {
        self.settings = settings
        self.api = api ?? APIClient(baseURL: settings.baseURL)
        self.notificationService = notificationService ?? NotificationService(api: self.api)
        self.notificationService.attach(self)
        startPolling()
        Task { [weak self] in self?.syncLaunchAtLogin() }
    }

    var recentSessions: [Session] {
        recentSessionsCache
    }

    private var recentSessionsCache: [Session] = []

    var unreadCount: Int {
        notifications.filter(\.isUnread).count
    }

    // MARK: - Search

    struct SessionSearchHit: Identifiable, Equatable {
        let sessionID: String
        let title: String
        let snippet: String
        let isActive: Bool

        var id: String { sessionID }
    }

    var hasSearchQuery: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Search hits collapsed to one row per session, preserving the server's
    /// relevance ordering.
    var searchHits: [SessionSearchHit] {
        let activeIDs = Set(sessions.filter(\.isActive).map(\.id))
        var seen = Set<String>()
        var hits: [SessionSearchHit] = []
        for result in searchResults {
            guard seen.insert(result.sessionId).inserted else { continue }
            let name = result.sessionName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let title: String
            if !name.isEmpty {
                title = name
            } else if let session = sessions.first(where: { $0.id == result.sessionId }) {
                title = session.displayTitle
            } else {
                title = result.sessionId
            }
            hits.append(SessionSearchHit(
                sessionID: result.sessionId,
                title: title,
                snippet: result.snippet.replacingOccurrences(of: "\n", with: " "),
                isActive: activeIDs.contains(result.sessionId)
            ))
        }
        return hits
    }

    /// Debounced session search driven by the search field. Clears results for
    /// blank queries or when the server is down.
    func setSearchQuery(_ query: String) {
        if searchQuery != query { searchQuery = query }
        searchTask?.cancel()
        searchResults = []
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard serverState == .running, !trimmed.isEmpty else { return }
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, let self else { return }
            guard let results = try? await self.api.search(query: trimmed, limit: 50) else { return }
            guard !Task.isCancelled else { return }
            self.searchResults = results
        }
    }

    func openOmnivueSearch() {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = DeepLink.searchURL(baseURL: settings.baseURL, query: trimmed) else { return }
        open(url)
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
            if serverState != .running { serverState = .running }
            if let status = try? await api.status() {
                if version != status.version { version = status.version }
                if pid != status.pid { pid = status.pid }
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
                updateSessions([])
                notifications = []
                searchResults = []
                version = nil
                pid = nil
            }
            stopSSE()
        }
    }

    private func loadSessions() async {
        guard let list = try? await api.sessions() else { return }
        guard list != sessions else { return }
        updateSessions(list)
    }

    private func updateSessions(_ allSessions: [Session]) {
        let parents = allSessions.filter { $0.parentId == nil }
        sessions = parents
        recentSessionsCache = Array(parents
            .sorted { ($0.updatedDate ?? .distantPast) > ($1.updatedDate ?? .distantPast) }
            .prefix(settings.recentCount))
    }

    private func loadNotifications() async {
        if let list = try? await api.notifications(limit: 50), list != notifications {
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

    // MARK: - Updates

    /// Runs `omnivue upgrade --check` against the embedded binary. Transient
    /// results (up to date, failure) revert to `.idle` after a moment. Always
    /// actionable: a re-check overwrites any pinned `.updateAvailable` state.
    func checkForUpdates() {
        switch updateState {
        case .checking, .upgrading: return
        case .idle, .failed, .updateAvailable, .upToDate, .upgraded: break
        }
        updateState = .checking
        Task { [weak self] in
            guard let self, let client = self.upgradeClient else {
                self?.updateState = .failed("omnivue binary not found")
                return
            }
            let result = await client.check()
            switch result {
            case .updateAvailable(let latest, let current):
                self.updateState = .updateAvailable(latest: latest, current: current)
            case .upToDate(let current):
                self.updateState = .upToDate(current: current)
                self.settleUpdateState(from: .upToDate(current: current), to: .idle)
            case .error(let message):
                self.updateState = .failed(message)
                self.settleUpdateState(from: .failed(message), to: .idle)
            }
        }
    }

    /// Runs `omnivue upgrade`, replacing the embedded binary in place. On
    /// success a running server is restarted so the new binary takes effect.
    func upgradeToLatest() {
        guard case .updateAvailable(let latest, _) = updateState else { return }
        updateState = .upgrading(latest: latest)
        Task { [weak self] in
            guard let self, let client = self.upgradeClient else {
                self?.updateState = .failed("omnivue binary not found")
                return
            }
            let result = await client.upgrade()
            switch result {
            case .upgraded(_, let to):
                self.updateState = .upgraded(to: to)
                self.settleUpdateState(from: .upgraded(to: to), to: .idle)
                if self.serverState == .running {
                    await self.restartServer()
                }
            case .message:
                self.updateState = .upToDate(current: "")
                self.settleUpdateState(from: .upToDate(current: ""), to: .idle)
            case .error(let message):
                self.updateState = .failed(message)
                self.settleUpdateState(from: .failed(message), to: .idle)
            }
        }
    }

    private var upgradeClient: UpgradeClient? {
        guard let binaryURL = ServerProcess.embeddedBinaryURL(in: .main) else { return nil }
        return UpgradeClient(binaryURL: binaryURL)
    }

    /// Reverts a transient update state back to `.idle` after a short delay.
    /// Only resets if `updateState` is still the expected value, so a newer
    /// interaction is never clobbered by a stale settle.
    private func settleUpdateState(from expected: UpdateState, to state: UpdateState) {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            guard let self, self.updateState == expected else { return }
            self.updateState = state
        }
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

    /// Copies the agent resume command (`binary + resume flag`) for a session
    /// to the pasteboard. No-op when the server has no command for the agent.
    func copyResumeCommand(_ session: Session) {
        Task {
            guard let command = try? await api.resumeCommand(sessionID: session.id),
                  let relative = command.relative else { return }
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(relative, forType: .string)
        }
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

    func setNotificationsEnabled(_ enabled: Bool) async {
        if enabled {
            _ = await notificationService.requestAuthorization()
        }
        var updated = notificationSettings
        updated.enabled = enabled
        notificationSettings = updated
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
