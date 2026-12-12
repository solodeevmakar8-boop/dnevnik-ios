// Swift 5.10 / iOS 17 — provider abstraction; one implementation per school portal
import Foundation

protocol DiaryProvider: Sendable {
    func fetchSnapshot() async throws -> DiarySnapshot
}

enum DiaryError: LocalizedError {
    case portalNotConfigured, gounnMappingPending
    var errorDescription: String? {
        switch self {
        case .portalNotConfigured:
            return "Подключение к порталу школы не настроено. Нужна реализация DiaryProvider под конкретный дневник (см. README, раздел «Реальный дневник»)."
        case .gounnMappingPending:
            return "Вход в дневник НН выполнен. Разбор оценок включится после записи структуры сайта: «Вид» → «Запись структуры» → «Отчёт»."
        }
    }
}

/// Placeholder for a real portal (MESH, Дневник.ру, ...). Intentionally fails loudly:
/// no endpoint is known to be valid, so none is invented.
struct SchoolPortalProvider: DiaryProvider {
    func fetchSnapshot() async throws -> DiarySnapshot { throw DiaryError.portalNotConfigured }
}

enum Session: String {
    case signedOut, demo, gounn
}

enum ProviderRegistry {
    static func provider(for session: Session) -> DiaryProvider {
        switch session {
        case .demo: return DemoProvider()
        case .gounn: return GounnProvider()
        case .signedOut: return SchoolPortalProvider()
        }
    }
}

/// edu.gounn.ru: login is real (Gosuslugi in WKWebView); data mapping stays gated until the site's
/// real requests/shapes are recorded. The mobile `apiv3` needs a devkey that is not available here.
struct GounnProvider: DiaryProvider {
    func fetchSnapshot() async throws -> DiarySnapshot { throw DiaryError.gounnMappingPending }
}
