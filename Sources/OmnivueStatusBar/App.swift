import SwiftUI
import ServiceManagement
import OmnivueStatusBarCore

@main
struct OmnivueStatusBarApp: App {
    @StateObject private var appState = AppState()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuView(state: appState)
        } label: {
            StatusBarLabel(state: appState)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

extension AppState {
    /// Keeps the launch-at-login toggle consistent with the system.
    func syncLaunchAtLogin() {
        if #available(macOS 13.0, *) {
            settings.launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    func applyLaunchAtLogin(_ enabled: Bool) {
        Task.detached(priority: .userInitiated) {
            await Self.registerLaunchItem(enabled)
        }
    }

    /// `SMAppService` calls can be slow (they talk to the system's launch
    /// services), so never run them on the main thread.
    nonisolated private static func registerLaunchItem(_ enabled: Bool) async {
        if #available(macOS 13.0, *) {
            let status = SMAppService.mainApp.status
            if enabled, status != .enabled {
                try? SMAppService.mainApp.register()
            } else if !enabled, status != .notRegistered, status != .requiresApproval {
                try? await SMAppService.mainApp.unregister()
            }
        }
    }
}
