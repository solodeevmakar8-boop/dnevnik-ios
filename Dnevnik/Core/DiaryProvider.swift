// Swift 5.10 / iOS 17 — provider abstraction; one implementation per school portal
import Foundation

protocol DiaryProvider: Sendable {
    func fetchSnapshot() async throws -> DiarySnapshot
}

enum DiaryError: LocalizedError {
    case portalNotConfigured, meshMappingPending, sessionExpired
    var errorDescription: String? {
        switch self {
        case .portalNotConfigured:
            return "Подключение к порталу школы не настроено. Нужна реализация DiaryProvider под конкретный дневник (см. README, раздел «Реальный дневник»)."
        case .meshMappingPending:
            return "Вход в МЭШ выполнен. Разбор оценок и заданий включится после проверки структуры ответов: «Вид» → «Диагностика МЭШ» → «Поделиться»."
        case .sessionExpired:
            return "Сессия МЭШ истекла — выйдите и войдите заново."
        }
    }
}

/// Placeholder for a real portal (MESH, Дневник.ру, ...). Intentionally fails loudly:
/// no endpoint is known to be valid, so none is invented.
struct SchoolPortalProvider: DiaryProvider {
    func fetchSnapshot() async throws -> DiarySnapshot { throw DiaryError.portalNotConfigured }
}

enum Session: String {
    case signedOut, demo, mesh
}

enum ProviderRegistry {
    static func provider(for session: Session) -> DiaryProvider {
        switch session {
        case .demo: return DemoProvider()
        case .mesh: return MeshProvider()
        case .signedOut: return SchoolPortalProvider()
        }
    }
}

/// MESH: login and transport are real; response mapping stays gated until response shapes are verified.
struct MeshProvider: DiaryProvider {
    func fetchSnapshot() async throws -> DiarySnapshot {
        guard Keychain.get(MeshKeys.access) != nil else { throw DiaryError.sessionExpired }
        throw DiaryError.meshMappingPending
    }
}
