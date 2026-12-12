// Swift 5.10 / iOS 17 — MESH (school.mos.ru) HTTP client + response-shape diagnostics
// Provenance: token cookie `aupd_token` and headers (Authorization Bearer, X-Mes-Subsystem) come from
// public third-party MESH clients (fosyxx/mesh-api, OctoDiary). Response schemas are NOT verified here.
import Foundation

enum MeshKeys {
    static let access = "mesh.aupd_token"
    static let refresh = "mesh.aupd_refresh_token"
}

/// Never follow redirects: custom auth headers must not leave school.mos.ru.
private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct MeshClient {
    enum ClientError: LocalizedError {
        case noToken
        var errorDescription: String? { "Нет токена МЭШ — войдите через Госуслуги." }
    }

    private static let session = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)

    func get(_ path: String, query: [URLQueryItem] = [], subsystem: String = "familyweb",
             profileID: String? = nil) async throws -> (status: Int, data: Data) {
        guard let token = Keychain.get(MeshKeys.access) else { throw ClientError.noToken }
        guard var comps = URLComponents(string: "https://school.mos.ru" + path) else { throw URLError(.badURL) }
        if !query.isEmpty { comps.queryItems = query }
        guard let url = comps.url, url.host == "school.mos.ru" else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        req.httpShouldHandleCookies = false
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue(token, forHTTPHeaderField: "Auth-Token")
        req.setValue("aupd_token=\(token)", forHTTPHeaderField: "Cookie")
        req.setValue(subsystem, forHTTPHeaderField: "X-Mes-Subsystem")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let profileID { req.setValue(profileID, forHTTPHeaderField: "Profile-Id") }
        let (data, resp) = try await Self.session.data(for: req)
        return ((resp as? HTTPURLResponse)?.statusCode ?? -1, data)
    }
}

/// Describes JSON structure only: key names and value types, never values (no personal data).
enum MeshShape {
    static func describe(_ value: Any, depth: Int = 0) -> String {
        let pad = String(repeating: "  ", count: depth)
        if depth > 6 { return pad + "…" }
        if let d = value as? [String: Any] {
            return d.keys.sorted().map { key -> String in
                let v = d[key]!
                if v is [String: Any] || v is [Any] {
                    return "\(pad)\(key):\n" + describe(v, depth: depth + 1)
                }
                return "\(pad)\(key): \(scalarType(v))"
            }.joined(separator: "\n")
        }
        if let a = value as? [Any] {
            guard let first = a.first else { return pad + "[] (empty)" }
            let head = "\(pad)[\(a.count)] of:"
            if first is [String: Any] || first is [Any] { return head + "\n" + describe(first, depth: depth + 1) }
            return head + " " + scalarType(first)
        }
        return pad + scalarType(value)
    }

    private static func scalarType(_ v: Any) -> String {
        if v is NSNull { return "null" }
        if let n = v as? NSNumber { return CFGetTypeID(n) == CFBooleanGetTypeID() ? "bool" : "number" }
        if let s = v as? String {
            if s.range(of: #"^\d{4}-\d{2}-\d{2}"#, options: .regularExpression) != nil { return "string(date)" }
            return "string"
        }
        return "other"
    }

    /// Integer ids found under keys "student_id" (first) and "id".
    static func idCandidates(_ json: Any) -> [String] {
        var primary: [String] = [], secondary: [String] = []
        func walk(_ v: Any, _ key: String?) {
            if let d = v as? [String: Any] {
                for k in d.keys.sorted() { walk(d[k]!, k) }
            } else if let a = v as? [Any] {
                for x in a.prefix(10) { walk(x, key) }
            } else if let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), let key {
                let s = n.stringValue
                if key == "student_id", !primary.contains(s) { primary.append(s) }
                if key == "id", !secondary.contains(s) { secondary.append(s) }
            }
        }
        walk(json, nil)
        return primary + secondary.filter { !primary.contains($0) }
    }
}

@MainActor
final class MeshDiagnostics: ObservableObject {
    @Published var report = ""
    @Published var running = false

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    func run() async {
        running = true
        defer { running = false }
        var out = ["Диагностика МЭШ, \(Date().formatted(date: .abbreviated, time: .shortened))",
                   "Токен: \(Keychain.get(MeshKeys.access) == nil ? "нет" : "есть")"]
        let client = MeshClient()
        do {
            let profile = try await client.get("/api/family/web/v1/profile")
            out.append("\nGET /api/family/web/v1/profile → HTTP \(profile.status)")
            guard profile.status == 200, let json = try? JSONSerialization.jsonObject(with: profile.data) else {
                out.append(profile.status == 401 ? "Токен не принят (401): войдите заново." : "Тело не JSON или статус не 200.")
                report = out.joined(separator: "\n"); return
            }
            out.append(MeshShape.describe(json))

            let now = Date()
            let from30 = Self.day.string(from: now.addingTimeInterval(-30 * 86400))
            let today = Self.day.string(from: now)
            let to14 = Self.day.string(from: now.addingTimeInterval(14 * 86400))
            for id in MeshShape.idCandidates(json).prefix(4) {
                let marks = try await client.get("/api/family/mobile/v1/marks",
                    query: [.init(name: "student_id", value: id), .init(name: "from", value: from30), .init(name: "to", value: today)],
                    subsystem: "familymp", profileID: id)
                out.append("\nGET /api/family/mobile/v1/marks (student_id candidate #\(id.count) digits) → HTTP \(marks.status)")
                if marks.status == 200, let j = try? JSONSerialization.jsonObject(with: marks.data) {
                    out.append(MeshShape.describe(j))
                    let hw = try await client.get("/api/family/mobile/v1/homeworks",
                        query: [.init(name: "student_id", value: id), .init(name: "from", value: today), .init(name: "to", value: to14)],
                        subsystem: "familymp", profileID: id)
                    out.append("\nGET /api/family/mobile/v1/homeworks → HTTP \(hw.status)")
                    if hw.status == 200, let j2 = try? JSONSerialization.jsonObject(with: hw.data) {
                        out.append(MeshShape.describe(j2))
                    }
                    break
                }
            }
        } catch {
            out.append("Ошибка: \(error.localizedDescription)")
        }
        report = out.joined(separator: "\n")
    }
}
