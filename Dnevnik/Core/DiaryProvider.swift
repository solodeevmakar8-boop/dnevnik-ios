// Swift 5.10 / iOS 17 — provider abstraction; one implementation per school portal
import Foundation

protocol DiaryProvider: Sendable {
    func fetchSnapshot() async throws -> DiarySnapshot
}

enum DiaryError: LocalizedError {
    case portalNotConfigured
    var errorDescription: String? {
        switch self {
        case .portalNotConfigured:
            return "Подключение к порталу школы не настроено. Нужна реализация DiaryProvider под конкретный дневник (см. README, раздел «Реальный дневник»)."
        }
    }
}

/// Placeholder for a real portal (MESH, Дневник.ру, ...). Intentionally fails loudly:
/// no endpoint is known to be valid, so none is invented.
struct SchoolPortalProvider: DiaryProvider {
    func fetchSnapshot() async throws -> DiarySnapshot { throw DiaryError.portalNotConfigured }
}

enum Session: String {
    case signedOut, demo, gosuslugi
}

enum ProviderRegistry {
    static func provider(for session: Session) -> DiaryProvider {
        switch session {
        case .demo: return DemoProvider()
        case .gosuslugi, .signedOut: return SchoolPortalProvider()
        }
    }
}
