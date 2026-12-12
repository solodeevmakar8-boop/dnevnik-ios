// Swift 5.10 / iOS 17 — app entry
import SwiftUI
import UserNotifications

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

@main
struct DnevnikApp: App {
    @StateObject private var app = AppModel()
    @StateObject private var theme = ThemeStore()
    @Environment(\.scenePhase) private var phase
    private static let notificationDelegate = NotificationDelegate()

    init() { UNUserNotificationCenter.current().delegate = Self.notificationDelegate }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .environmentObject(theme)
                .tint(theme.accent)
                .task { await app.refresh() }
        }
        .onChange(of: phase) { _, new in
            if new == .background { BackgroundRefresher.schedule() }
        }
        .backgroundTask(.appRefresh(BackgroundRefresher.taskID)) {
            await BackgroundRefresher.run()
        }
    }
}
