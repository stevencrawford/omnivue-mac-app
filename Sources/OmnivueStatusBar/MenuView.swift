import SwiftUI
import OmnivueStatusBarCore

struct MenuView: View {
    @ObservedObject var state: AppState
    @Environment(\.dismiss) private var dismiss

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
                if state.serverState == .running || state.errorMessage != nil {
                    Divider()
                    serverActions
                }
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
            updatesSection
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
                .lineLimit(1)
            if let version = state.version {
                Text("v\(versionText(version))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .layoutPriority(-1)
            }
            Spacer()
            headerActions
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var headerActions: some View {
        switch state.serverState {
        case .running:
            headerIcon("stop.fill", color: .red, label: "Stop Server") {
                Task { await state.stopServer() }
            }
        case .notRunning, .error:
            headerIcon("play.fill", color: .green, label: "Start Omnivue") {
                Task { await state.startServer() }
            }
        case .starting, .restarting:
            ProgressView()
                .controlSize(.small)
                .frame(width: 18, height: 18)
        }
    }

    private func headerIcon(_ systemName: String, color: Color, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11))
                .foregroundStyle(color)
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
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
            if !state.searchQuery.isEmpty {
                Button {
                    state.setSearchQuery("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Clear search")
                }
                .buttonStyle(.plain)
            }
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
            dismissPanel()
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
                    CaptionText(hit.snippet)
                        .padding(.leading, 12)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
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
        .buttonStyle(MenuRowButtonStyle())
    }

    // MARK: - Server actions

    private var serverActions: some View {
        Group {
            if state.serverState == .running {
                actionButton("Open in Browser") { state.openHome() }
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
        Button(action: action) {
            Text(title)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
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
        SessionRow(session: session) {
            state.openSession(session)
        } onCopy: {
            state.copyResumeCommand(session)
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
                            NotificationGlyph(kind: notification.kind, severity: notification.severity ?? "")
                            Text(notification.displayTitle)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(MenuRowButtonStyle())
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
        }
    }

    private var notificationsBinding: Binding<Bool> {
        Binding(
            get: { state.notificationSettings.enabled },
            set: { newValue in Task { await state.setNotificationsEnabled(newValue) } }
        )
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { state.settings.launchAtLogin },
            set: { state.settings.launchAtLogin = $0; state.applyLaunchAtLogin($0) }
        )
    }

    // MARK: - Updates

    @ViewBuilder
    private var updatesSection: some View {
        if case .updateAvailable(let latest, _) = state.updateState {
            Button {
                confirmUpgrade(to: latest)
            } label: {
                upgradeRow(latest: latest, isInstalling: false)
            }
            .buttonStyle(MenuRowButtonStyle())
        } else if case .upgrading(let latest) = state.updateState {
            upgradeRow(latest: latest, isInstalling: true)
        }
        updateCheckRow
    }

    /// The pinned upgrade row. While installation is in progress the download
    /// icon is swapped for a spinner so the version being installed stays in
    /// view.
    private func upgradeRow(latest: String, isInstalling: Bool) -> some View {
        HStack(spacing: 6) {
            if isInstalling {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 11))
            }
            Text("Upgrade to v\(versionText(latest))")
                .fontWeight(.medium)
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var updateCheckRow: some View {
        switch state.updateState {
        case .idle, .updateAvailable:
            updateCheckButton
        case .checking:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking for updates…")
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
        case .upToDate:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(.green)
                Text("Omnivue is up to date")
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
        case .upgrading(_):
            EmptyView()
        case .upgraded(let to):
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(.green)
                Text("Upgraded to v\(versionText(to))")
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
        case .failed:
            Button {
                state.checkForUpdates()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                    Text("Update check failed")
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(MenuRowButtonStyle())
        }
    }

    private var updateCheckButton: some View {
        Button {
            state.checkForUpdates()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11))
                Text("Check for updates")
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
    }

    /// Confirms before replacing the embedded binary in place.
    private func confirmUpgrade(to version: String) {
        let alert = NSAlert()
        alert.messageText = "Upgrade Omnivue to v\(versionText(version))?"
        alert.informativeText = "Downloads and installs the update, then restarts the Omnivue server."
        alert.addButton(withTitle: "Upgrade")
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .informational
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        state.upgradeToLatest()
    }

    // MARK: - Quit

    private var quitButton: some View {
        Button {
            NSApplication.shared.terminate(nil)
        } label: {
            Text("Quit")
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowButtonStyle())
    }

    // MARK: - Helpers

    /// Strips a leading "v" from a version string so the UI's own "v" prefix
    /// never doubles up when a tag already carries it.
    private func versionText(_ version: String) -> String {
        let trimmed = version.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.first == "v" || trimmed.first == "V" else { return trimmed }
        return String(trimmed.dropFirst())
    }

    /// Closes the status bar window. With `.menuBarExtraStyle(.window)` the
    /// panel is an `NSPanel`; SwiftUI's `dismiss` can be unreliable here, so
    /// also close it directly via AppKit.
    private func dismissPanel() {
        dismiss()
        NSApp.keyWindow?.close()
    }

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
        if let image = Self.statusBarIcon {
            Image(nsImage: image)
        } else {
            Image(systemName: state.serverState == .running ? "circle.fill" : "circle.dotted")
                .foregroundStyle(state.serverState == .running ? Color.green : Color.secondary)
        }
    }
}

/// Matches the blue highlight AppKit draws behind a hovered native menu item.
/// Titles and symbols inherit white while hovered; sub-caption text follows via
/// the `rowHover` environment value.
struct MenuRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        MenuRowHighlight(isPressed: configuration.isPressed, label: configuration.label)
    }
}

private struct MenuRowHighlight<Label: View>: View {
    @State private var isHovered = false
    let isPressed: Bool
    let label: Label

    var body: some View {
        label
            .foregroundStyle(isHovered ? Color.white : Color.primary)
            .environment(\.rowHover, isHovered)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isPressed ? Color.accentColor.opacity(0.75) : (isHovered ? Color.accentColor : Color.clear))
            )
            .onHover { isHovered = $0 }
    }
}

/// Caption text that flips to white while its row is hover-highlighted.
private struct CaptionText: View {
    @Environment(\.rowHover) private var hovering
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.caption)
            .lineLimit(1)
            .foregroundStyle(hovering ? Color.white : Color.secondary)
    }
}

/// A recent-session row: a full-width open button plus a trailing copy button
/// that copies the agent resume command. Hover is hoisted to the container so
/// the whole row (including the copy icon) highlights as one blue pill.
private struct SessionRow: View {
    @State private var isHovered = false
    @State private var copied = false
    let session: Session
    let onOpen: () -> Void
    let onCopy: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onOpen) {
                HStack(spacing: 6) {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 6))
                        .foregroundStyle(session.isActive ? Color.blue : Color.gray.opacity(0.6))
                    Text(session.displayTitle)
                        .lineLimit(1)
                    Spacer()
                    CaptionText(session.agentLabel)
                }
                .padding(.leading, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                onCopy()
                withAnimation(.easeInOut(duration: 0.15)) { copied = true }
                Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    withAnimation(.easeInOut(duration: 0.15)) { copied = false }
                }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 10))
                    .foregroundStyle(copied ? Color.green : (isHovered ? Color.white : Color.secondary))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy resume command")
            .help("Copy \(session.agentLabel) resume command")
        }
        .padding(.trailing, 4)
        .foregroundStyle(isHovered ? Color.white : Color.primary)
        .environment(\.rowHover, isHovered)
        .background(
            RoundedRectangle(cornerRadius: 5)
                .fill(isHovered ? Color.accentColor : Color.clear)
        )
        .onHover { isHovered = $0 }
    }
}

/// Per-kind glyph for notification rows; secondary icons go white on hover.
/// Kinds mirror the server UI's `NotificationRow` so the menu and the web
/// panel agree on what each notification means.
private struct NotificationGlyph: View {
    @Environment(\.rowHover) private var hovering
    let kind: String?
    let severity: String

    var body: some View {
        let symbol = Self.symbol(kind: kind, severity: severity)
        Image(systemName: symbol.name)
            .font(.system(size: 9))
            .foregroundStyle(hovering ? Color.white : symbol.color)
            .frame(width: 12)
    }

    /// Maps a notification kind to an SF Symbol and tint, falling back to the
    /// severity-based glyph for unknown kinds.
    private static func symbol(kind: String?, severity: String) -> (name: String, color: Color) {
        switch kind {
        case "task_complete", "status_completed":
            return ("checkmark.circle", .green)
        case "question":
            return ("questionmark.circle", .blue)
        case "exit_plan_mode":
            return ("map.fill", .orange)
        case "permission_request":
            return ("shield.fill", .orange)
        default:
            return severity == "attention"
                ? ("exclamationmark", .orange)
                : ("info", .secondary)
        }
    }
}

private struct RowHoverKey: EnvironmentKey {
    static let defaultValue = false
}

private extension EnvironmentValues {
    var rowHover: Bool {
        get { self[RowHoverKey.self] }
        set { self[RowHoverKey.self] = newValue }
    }
}
