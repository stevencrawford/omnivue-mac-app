import SwiftUI
import OmnivueStatusBarCore

struct MenuView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            statusHeader
            Divider()
            serverActions
            if !state.activeSessions.isEmpty {
                Divider()
                activeSection
            }
            if !state.recentSessions.isEmpty {
                Divider()
                recentSection
            }
            Divider()
            notificationsSection
            Divider()
            settingsSection
            Divider()
            quitButton
        }
        .padding(4)
    }

    // MARK: - Status

    private var statusHeader: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(state.serverState == .running ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
            Text(statusText)
                .fontWeight(.semibold)
            if let version = state.version {
                Text("v\(version)")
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

    // MARK: - Server actions

    private var serverActions: some View {
        Group {
            if state.serverState == .running {
                Button("Open in Browser") { state.openHome() }
                Button("Restart Server") { Task { await state.restartServer() } }
                Button("Stop Server") { Task { await state.stopServer() } }
            } else {
                Button("Start Omnivue") { Task { await state.startServer() } }
            }
            if let error = state.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 8)
            }
        }
    }

    // MARK: - Sessions

    private var activeSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Active Sessions")
            ForEach(state.activeSessions.prefix(8)) { session in
                sessionRow(session)
            }
        }
    }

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
                Circle()
                    .fill(session.isActive ? Color.green : Color.gray)
                    .frame(width: 6, height: 6)
                Text(session.displayTitle)
                    .lineLimit(1)
                Spacer()
                Text(session.agentLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
        }
    }

    // MARK: - Notifications

    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Notifications")
            if state.unreadCount == 0 {
                Text("No unread notifications")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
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
                    }
                }
            }
        }
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Settings")
            Button {
                Task { await state.toggleNotifications() }
            } label: {
                HStack {
                    Text(state.notificationSettings.enabled ? "Notifications On" : "Notifications Off")
                    Spacer()
                    if state.notificationSettings.enabled {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 8)
            }
            Toggle("Launch at Login", isOn: launchAtLoginBinding)
                .padding(.horizontal, 8)
            Toggle("Unread Badge", isOn: unreadBadgeBinding)
                .padding(.horizontal, 8)
        }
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
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 2)
    }
}

struct StatusBarLabel: View {
    @ObservedObject var state: AppState

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: state.serverState == .running ? "circle.fill" : "circle.dotted")
                .foregroundStyle(state.serverState == .running ? Color.green : Color.secondary)
            if state.settings.showUnreadBadge, state.unreadCount > 0 {
                Text("\(state.unreadCount)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.orange)
            }
        }
    }
}
