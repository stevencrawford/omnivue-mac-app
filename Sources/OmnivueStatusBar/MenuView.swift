import SwiftUI
import OmnivueStatusBarCore

struct MenuView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            statusHeader
            Divider()
            searchField
            if state.hasSearchQuery {
                Divider()
                searchResultsSection
                Divider()
                searchInOmnivueButton
            } else {
                Divider()
                serverActions
                if !state.recentSessions.isEmpty {
                    Divider()
                    recentSection
                }
            }
            Divider()
            notificationsSection
            Divider()
            settingsSection
            Divider()
            quitButton
        }
        .padding(6)
        .frame(width: 300)
        .buttonStyle(.plain)
    }

    // MARK: - Status

    private var statusHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "circle.fill")
                .font(.system(size: 8))
                .foregroundStyle(state.serverState == .running ? Color.green : Color.gray)
            Text(statusText)
                .fontWeight(.semibold)
            if let version = state.version {
                Text("v\(version) · port \(String(state.settings.port))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("port \(String(state.settings.port))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private var statusText: String {
        switch state.serverState {
        case .notRunning: return "Omnivue not running"
        case .starting: return "Starting Omnivue…"
        case .running: return "Omnivue running"
        case .restarting: return "Restarting Omnivue…"
        case .error(let message): return message
        }
    }

    // MARK: - Search

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            TextField("Search sessions…", text: $state.searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .onChange(of: state.searchQuery) { newValue in
            state.setSearchQuery(newValue)
        }
    }

    private var searchResultsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Results")
            if state.searchHits.isEmpty {
                Text("No matches")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
            } else {
                ForEach(state.searchHits.prefix(8)) { hit in
                    searchHitRow(hit)
                }
            }
        }
    }

    private func searchHitRow(_ hit: AppState.SessionSearchHit) -> some View {
        Button {
            state.openSessionByID(hit.sessionID)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 6))
                        .foregroundStyle(hit.isActive ? Color.blue : Color.gray.opacity(0.6))
                    Text(hit.title)
                        .lineLimit(1)
                    Spacer()
                }
                if !hit.snippet.isEmpty {
                    Text(hit.snippet)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .padding(.leading, 12)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
    }

    private var searchInOmnivueButton: some View {
        Button {
            state.openOmnivueSearch()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 10))
                Text("Search all results in Omnivue")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
    }

    // MARK: - Server actions

    private var serverActions: some View {
        Group {
            if state.serverState == .running {
                actionButton("Open in Browser") { state.openHome() }
                actionButton("Restart Server") { Task { await state.restartServer() } }
                actionButton("Stop Server") { Task { await state.stopServer() } }
            } else {
                actionButton("Start Omnivue") { Task { await state.startServer() } }
            }
            if let error = state.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
            }
        }
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
    }

    // MARK: - Sessions

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Recent")
            ForEach(state.recentSessions) { session in
                sessionRow(session)
            }
        }
    }

    private func sessionRow(_ session: Session) -> some View {
        Button {
            state.openSession(session)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "circle.fill")
                    .font(.system(size: 6))
                    .foregroundStyle(session.isActive ? Color.blue : Color.gray.opacity(0.6))
                Text(session.displayTitle)
                    .lineLimit(1)
                Spacer()
                Text(session.agentLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
    }

    // MARK: - Notifications

    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Notifications")
            if state.unreadCount == 0 {
                Text("No unread notifications")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
            } else {
                ForEach(state.notifications.filter(\.isUnread).prefix(5)) { notification in
                    Button {
                        state.openNotification(notification)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: notification.severity == "attention" ? "exclamationmark" : "info")
                                .font(.system(size: 9))
                                .foregroundStyle(notification.severity == "attention" ? Color.orange : Color.secondary)
                                .frame(width: 12)
                            Text(notification.displayTitle)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                }
            }
        }
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Settings")
            Toggle(state.notificationSettings.enabled ? "Notifications On" : "Notifications Off", isOn: notificationsBinding)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
            Toggle("Launch at Login", isOn: launchAtLoginBinding)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
            Toggle("Unread Badge", isOn: unreadBadgeBinding)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
        }
    }

    private var notificationsBinding: Binding<Bool> {
        Binding(
            get: { state.notificationSettings.enabled },
            set: { _ in Task { await state.toggleNotifications() } }
        )
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { state.settings.launchAtLogin },
            set: { state.settings.launchAtLogin = $0; state.applyLaunchAtLogin($0) }
        )
    }

    private var unreadBadgeBinding: Binding<Bool> {
        Binding(
            get: { state.settings.showUnreadBadge },
            set: { state.settings.showUnreadBadge = $0 }
        )
    }

    // MARK: - Quit

    private var quitButton: some View {
        Button("Quit Omnivue Status Bar") {
            NSApplication.shared.terminate(nil)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 4)
    }
}

struct StatusBarLabel: View {
    @ObservedObject var state: AppState

    private static let statusBarIcon: NSImage? = {
        guard let url = Bundle.main.url(forResource: "StatusBarIcon", withExtension: "png"),
              let image = NSImage(contentsOf: url) else {
            return nil
        }
        image.isTemplate = true
        image.size = NSSize(width: 18, height: 18)
        return image
    }()

    var body: some View {
        HStack(spacing: 4) {
            if let image = Self.statusBarIcon {
                Image(nsImage: image)
            } else {
                Image(systemName: state.serverState == .running ? "circle.fill" : "circle.dotted")
                    .foregroundStyle(state.serverState == .running ? Color.green : Color.secondary)
            }
            if state.settings.showUnreadBadge, state.unreadCount > 0 {
                Text(verbatim: "\(state.unreadCount)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.orange)
            }
        }
    }
}
