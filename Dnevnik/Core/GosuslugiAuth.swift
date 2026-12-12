// Swift 5.10 / iOS 17 — "Sign in with Gosuslugi" (ESIA OAuth2 code flow via ASWebAuthenticationSession)
import AuthenticationServices
import UIKit

/// ALL VALUES UNSET. They come from registering your information system with ESIA
/// (Gosuslugi tech portal) and from the diary operator. Until filled, sign-in reports "not configured".
/// The authorization code is exchanged on YOUR backend: ESIA client authentication requires a
/// signed request (GOST crypto), which must not live inside an app binary.
struct EsiaConfig {
    var authorizeURL: URL? = nil       // ESIA authorize endpoint — from your ESIA registration
    var clientID: String? = nil        // mnemonic of your registered system
    var scope: String? = nil           // scopes approved for your system
    var redirectURI: String? = nil     // must use scheme "dnevnik://", e.g. dnevnik://auth
    var tokenExchangeURL: URL? = nil   // your backend: POST {code, redirect_uri} -> {access_token}

    var isConfigured: Bool {
        authorizeURL != nil && clientID != nil && scope != nil && redirectURI != nil && tokenExchangeURL != nil
    }
    static let current = EsiaConfig()
}

enum AuthError: LocalizedError {
    case notConfigured, cancelled, badCallback, stateMismatch, exchangeFailed
    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Вход через Госуслуги не настроен: нужна регистрация системы в ЕСИА и серверная часть обмена кода. См. README."
        case .cancelled: return "Вход отменён."
        case .badCallback: return "Госуслуги вернули некорректный ответ."
        case .stateMismatch: return "Не совпал параметр state — вход прерван."
        case .exchangeFailed: return "Серверу не удалось обменять код на токен."
        }
    }
}

final class GosuslugiAuth: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let tokenKey = "gosuslugi.access_token"
    private var webSession: ASWebAuthenticationSession?

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.keyWindow ?? ASPresentationAnchor()
    }

    @MainActor
    func signIn() async throws {
        let cfg = EsiaConfig.current
        guard cfg.isConfigured, let base = cfg.authorizeURL, let clientID = cfg.clientID,
              let scope = cfg.scope, let redirect = cfg.redirectURI,
              let exchange = cfg.tokenExchangeURL,
              var comps = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw AuthError.notConfigured
        }
        let state = UUID().uuidString
        comps.queryItems = [
            .init(name: "response_type", value: "code"),
            .init(name: "client_id", value: clientID),
            .init(name: "redirect_uri", value: redirect),
            .init(name: "scope", value: scope),
            .init(name: "state", value: state),
        ]
        guard let authURL = comps.url else { throw AuthError.notConfigured }

        let callback: URL = try await withCheckedThrowingContinuation { cont in
            let s = ASWebAuthenticationSession(url: authURL, callbackURLScheme: URL(string: redirect)?.scheme) { url, error in
                if let error {
                    if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                        cont.resume(throwing: AuthError.cancelled)
                    } else {
                        cont.resume(throwing: error)
                    }
                } else if let url {
                    cont.resume(returning: url)
                } else {
                    cont.resume(throwing: AuthError.badCallback)
                }
            }
            s.presentationContextProvider = self
            self.webSession = s
            if !s.start() { cont.resume(throwing: AuthError.badCallback) }
        }
        webSession = nil

        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let code = items.first(where: { $0.name == "code" })?.value else { throw AuthError.badCallback }
        guard items.first(where: { $0.name == "state" })?.value == state else { throw AuthError.stateMismatch }

        var req = URLRequest(url: exchange)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["code": code, "redirect_uri": redirect])
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200,
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = obj["access_token"] as? String, !token.isEmpty else { throw AuthError.exchangeFailed }
        Keychain.set(token, for: Self.tokenKey)
    }
}
