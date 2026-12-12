// Swift 5.10 / iOS 17 — app state: session, data, notifications toggle, homework completion
import Foundation
import SwiftUI
import WebKit

@MainActor
final class AppModel: ObservableObject {
    @Published var session: Session {
        didSet { UserDefaults.standard.set(session.rawValue, forKey: "session") }
    }
    @Published var notificationsEnabled: Bool {
        didSet { UserDefaults.standard.set(notificationsEnabled, forKey: "notifications.enabled") }
    }
    @Published var doneHomework: Set<String> {
        didSet { UserDefaults.standard.set(Array(doneHomework), forKey: "homework.done") }
    }
    @Published private(set) var snapshot: DiarySnapshot?
    @Published private(set) var isLoading = false
    @Published private(set) var errorText: String?

    init() {
        let d = UserDefaults.standard
        session = Session(rawValue: d.string(forKey: "session") ?? "") ?? .signedOut
        notificationsEnabled = d.bool(forKey: "notifications.enabled")
        doneHomework = Set(d.stringArray(forKey: "homework.done") ?? [])
    }

    func refresh() async {
        guard session != .signedOut, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let snap = try await ProviderRegistry.provider(for: session).fetchSnapshot()
            snapshot = snap
            errorText = nil
            await GradeWatcher.process(snap, notify: notificationsEnabled)
        } catch {
            errorText = error.localizedDescription
        }
    }

    func startDemo() {
        session = .demo
        Task { await refresh() }
    }

    func completeMeshLogin(access: String, refreshToken: String?) {
        Keychain.set(access, for: MeshKeys.access)
        if let refreshToken { Keychain.set(refreshToken, for: MeshKeys.refresh) }
        session = .mesh
        Task { await refresh() }
    }

    func signOut() {
        session = .signedOut
        snapshot = nil
        errorText = nil
        Keychain.delete(MeshKeys.access)
        Keychain.delete(MeshKeys.refresh)
        WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                                                modifiedSince: .distantPast) {}
        UserDefaults.standard.removeObject(forKey: "grades.seen.v1")
    }

    func enableNotifications() async -> Bool {
        let granted = await Notifier.requestAuthorization()
        notificationsEnabled = granted
        if granted { BackgroundRefresher.schedule() }
        return granted
    }

    /// Demo-only: creates a new grade and runs the real detect -> notify path.
    func simulateNewGrade() async {
        DemoProvider.injectGrade()
        await refresh()
    }
}
