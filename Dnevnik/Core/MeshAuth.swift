// Swift 5.10 / iOS 17 — "Sign in with Gosuslugi" through MESH's own login page (WKWebView)
// The portal runs Mos ID / Gosuslugi login itself; we only read the resulting `aupd_token` cookie.
import SwiftUI
import WebKit

struct MeshWebView: UIViewRepresentable {
    let onToken: (_ access: String, _ refresh: String?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onToken: onToken) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()
        let web = WKWebView(frame: .zero, configuration: cfg)
        web.allowsBackForwardNavigationGestures = true
        web.load(URLRequest(url: URL(string: "https://school.mos.ru/")!))
        context.coordinator.start(web)
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) { coordinator.stop() }

    final class Coordinator {
        private let onToken: (String, String?) -> Void
        private var timer: Timer?
        private var finished = false

        init(onToken: @escaping (String, String?) -> Void) { self.onToken = onToken }

        func start(_ web: WKWebView) {
            timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self, weak web] _ in
                guard let self, let web, !self.finished else { return }
                web.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                    let mos = cookies.filter { $0.domain.hasSuffix("mos.ru") }
                    guard let access = mos.first(where: { $0.name == "aupd_token" && !$0.value.isEmpty })?.value,
                          !self.finished else { return }
                    self.finished = true
                    self.stop()
                    let refresh = mos.first(where: { $0.name == "aupd_refresh_token" && !$0.value.isEmpty })?.value
                    self.onToken(access, refresh)
                }
            }
        }

        func stop() { timer?.invalidate(); timer = nil }
    }
}

struct MeshLoginSheet: View {
    @EnvironmentObject var app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            MeshWebView { access, refresh in
                app.completeMeshLogin(access: access, refreshToken: refresh)
                dismiss()
            }
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle("Вход в МЭШ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Закрыть") { dismiss() } } }
        }
    }
}

struct MeshDiagnosticsView: View {
    @StateObject private var diag = MeshDiagnostics()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Снимает только названия полей и типы, без значений и персональных данных. Отправь отчёт разработчику, чтобы включить разбор оценок и заданий.")
                    .font(.footnote).foregroundStyle(.secondary)
                HStack {
                    Button(diag.running ? "Выполняется…" : "Запустить") { Task { await diag.run() } }
                        .buttonStyle(.borderedProminent).disabled(diag.running)
                    if !diag.report.isEmpty { ShareLink(item: diag.report) { Label("Поделиться", systemImage: "square.and.arrow.up") } }
                }
                if !diag.report.isEmpty {
                    Text(diag.report).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                }
            }
            .padding()
        }
        .navigationTitle("Диагностика МЭШ")
    }
}
