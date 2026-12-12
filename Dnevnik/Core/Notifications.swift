// Swift 5.10 / iOS 17 — new-grade detection, local notifications, background refresh
import BackgroundTasks
import Foundation
import UserNotifications

enum Notifier {
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func post(title: String, body: String, id: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(req)
    }
}

enum GradeWatcher {
    private static let key = "grades.seen.v1"

    /// Compares against the persisted set of seen grade IDs. First ever run only seeds the set.
    @discardableResult
    static func process(_ snap: DiarySnapshot, notify: Bool) async -> [Grade] {
        let defaults = UserDefaults.standard
        let current = Set(snap.grades.map(\.id))
        guard let stored = defaults.array(forKey: key) as? [String] else {
            defaults.set(Array(current), forKey: key)
            return []
        }
        let seen = Set(stored)
        let fresh = snap.grades.filter { !seen.contains($0.id) }.sorted { $0.date < $1.date }
        defaults.set(Array(seen.union(current)), forKey: key)
        if notify {
            for g in fresh.prefix(10) {
                await Notifier.post(title: "Новая оценка: \(g.value)",
                                    body: "\(snap.name(g.subjectID)) — \(g.kind)", id: g.id)
            }
        }
        return fresh
    }
}

enum BackgroundRefresher {
    static let taskID = "ru.dnevnik.app.refresh"

    static func schedule() {
        let req = BGAppRefreshTaskRequest(identifier: taskID)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }

    static func run() async {
        schedule()
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: "notifications.enabled"),
              let raw = defaults.string(forKey: "session"),
              let session = Session(rawValue: raw), session != .signedOut else { return }
        guard let snap = try? await ProviderRegistry.provider(for: session).fetchSnapshot() else { return }
        await GradeWatcher.process(snap, notify: true)
    }
}
