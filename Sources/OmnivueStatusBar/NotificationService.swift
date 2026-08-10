import Foundation
import UserNotifications
import OmnivueStatusBarCore

/// Delivers omnivue notifications as native macOS notifications, honoring the
/// server's own settings (enabled kinds, quiet hours) so there is a single
/// place to configure them. Clicking a notification opens the session deep link
/// and marks the notification read.
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    private let api: APIClient
    private let delivered: DeliveredStore
    private weak var appState: AppState?
    private var settings = NotificationSettings()

    private var center: UNUserNotificationCenter { UNUserNotificationCenter.current() }

    init(api: APIClient, delivered: DeliveredStore = DeliveredStore()) {
        self.api = api
        self.delivered = delivered
        super.init()
        center.delegate = self
    }

    func attach(_ state: AppState) {
        appState = state
    }

    func updateSettings(_ settings: NotificationSettings) {
        self.settings = settings
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func handleIncoming(_ notification: NotificationItem) {
        guard let kind = notification.kind else { return }
        guard settings.shouldDeliver(kind: kind) else { return }
        guard !delivered.contains(notification.id) else { return }
        delivered.insert(notification.id)

        let content = UNMutableNotificationContent()
        content.title = notification.displayTitle
        content.body = notification.preview ?? ""
        content.sound = .default
        if let sessionID = notification.sessionId {
            content.userInfo = ["sessionId": sessionID, "notificationId": notification.id]
        }
        let request = UNNotificationRequest(identifier: notification.id, content: content, trigger: nil)
        center.add(request)
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let sessionID = userInfo["sessionId"] as? String,
           let notificationID = userInfo["notificationId"] as? String {
            Task { @MainActor in
                try? await api.markNotificationsRead(ids: [notificationID])
                appState?.openSessionByID(sessionID)
            }
        }
        completionHandler()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
