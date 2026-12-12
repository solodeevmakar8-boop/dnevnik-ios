// Swift 5.10 / iOS 17 — edu.gounn.ru (Нижегородская образовательная платформа): login via Gosuslugi in a WKWebView
// + a structure-only request recorder (no values, no personal data) to derive the real API of the site.
import SwiftUI
import WebKit

@MainActor
final class GounnRecorder: ObservableObject {
    struct Entry { var method: String; var path: String; var queryKeys: [String]; var status: Int; var shape: String }

    @Published private(set) var entries: [String: Entry] = [:]
    @Published private(set) var pages: [String] = []
    @Published private(set) var outlines: [String: String] = [:]

    static let host = "edu.gounn.ru"

    /// Replaces numeric and long hex/uuid segments so paths carry no identifiers.
    static func normalize(_ path: String) -> String {
        path.split(separator: "/", omittingEmptySubsequences: false).map { seg -> String in
            let s = String(seg)
            if !s.isEmpty, s.allSatisfy(\.isNumber) { return "{n}" }
            if s.count >= 16, s.allSatisfy({ $0.isHexDigit || $0 == "-" }) { return "{id}" }
            return s
        }.joined(separator: "/")
    }

    func record(method: String, rawURL: String, status: Int, shape: String) {
        guard entries.count < 150,
              let url = URL(string: rawURL, relativeTo: URL(string: "https://\(Self.host)")),
              url.host == Self.host,
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return }
        let path = Self.normalize(comps.path)
        let keys = (comps.queryItems ?? []).map(\.name).sorted()
        let key = "\(method.uppercased()) \(path)?\(keys.joined(separator: "&")) \(status)"
        entries[key] = Entry(method: method.uppercased(), path: path, queryKeys: keys, status: status,
                             shape: String(shape.prefix(1500)))
    }

    func recordPage(_ url: URL) {
        let p = Self.normalize(url.path)
        if !pages.contains(p), pages.count < 80 { pages.append(p) }
    }

    func recordOutline(path: String, text: String) {
        let p = Self.normalize(path)
        if outlines[p] == nil, outlines.count < 12 { outlines[p] = String(text.prefix(2500)) }
    }

    var report: String {
        var out = ["Дневник НН — структура сайта (только имена полей и типы, без значений)",
                   "\nСтраницы:"] + pages.map { "  \($0)" }
        out.append("\nЗапросы страницы:")
        if entries.isEmpty { out.append("  (не записано — страница, вероятно, отдаётся сервером без XHR)") }
        for e in entries.values.sorted(by: { $0.path < $1.path }) {
            out.append("  \(e.method) \(e.path)" + (e.queryKeys.isEmpty ? "" : "?" + e.queryKeys.joined(separator: "&")) + " → HTTP \(e.status)")
            out.append("    \(e.shape)")
        }
        out.append("\nКаркас страниц (теги.классы ×число, заголовки таблиц):")
        for (p, t) in outlines.sorted(by: { $0.key < $1.key }) { out.append("  \(p)\n\(t)") }
        return out.joined(separator: "\n")
    }

    // Runs only on edu.gounn.ru; reports method, URL, status and the JSON *shape* of each XHR/fetch.
    static let hookJS = #"""
    (function(){
      if (location.hostname !== 'edu.gounn.ru') return;
      function shape(v,d){ d=d||0; if(d>5) return '…'; if(v===null) return 'null';
        if(Array.isArray(v)) return v.length ? '['+v.length+'] of '+shape(v[0],d+1) : '[] (empty)';
        if(typeof v==='object'){ return '{'+Object.keys(v).sort().map(function(k){return k+': '+shape(v[k],d+1)}).join(', ')+'}'; }
        if(typeof v==='string') return /^\d{4}-\d{2}-\d{2}/.test(v) ? 'string(date)' : 'string';
        return typeof v; }
      function send(m,u,s,body){ try{ var t; try{ t=shape(JSON.parse(body)); }catch(e){ t='non-json('+(body?body.length:0)+' chars)'; }
        window.webkit.messageHandlers.rec.postMessage({m:String(m),u:String(u),s:s,t:t}); }catch(e){} }
      var of=window.fetch;
      if(of){ window.fetch=function(input,init){ var m=(init&&init.method)||(input&&input.method)||'GET';
        var u=(typeof input==='string')?input:(input&&input.url);
        return of.apply(this,arguments).then(function(r){ try{ r.clone().text().then(function(b){send(m,u,r.status,b)}); }catch(e){} return r; }); }; }
      var oo=XMLHttpRequest.prototype.open, os=XMLHttpRequest.prototype.send;
      XMLHttpRequest.prototype.open=function(m,u){ this.__m=m; this.__u=u; return oo.apply(this,arguments); };
      XMLHttpRequest.prototype.send=function(){ var x=this; x.addEventListener('loadend',function(){ try{
        send(x.__m,x.__u,x.status,(x.responseType===''||x.responseType==='text')?x.responseText:''); }catch(e){} });
        return os.apply(this,arguments); };
    })();
    """#

    static let outlineJS = #"""
    (function(){ var c={}; document.querySelectorAll('*').forEach(function(e){ var n=e.tagName.toLowerCase();
      (typeof e.className==='string'?e.className.split(/\s+/):[]).forEach(function(k){ if(k){ var key=n+'.'+k; c[key]=(c[key]||0)+1; } }); });
      var top=Object.keys(c).sort(function(x,y){return c[y]-c[x]}).slice(0,60).map(function(k){return '    '+k+' ×'+c[k]});
      var th=Array.prototype.slice.call(document.querySelectorAll('th')).slice(0,30).map(function(t){return t.innerText.trim().slice(0,30)}).filter(Boolean);
      return top.join('\n') + (th.length ? '\n    th: ' + th.join(' | ') : ''); })()
    """#
}

struct GounnWebView: UIViewRepresentable {
    let startURL: URL
    let recorder: GounnRecorder
    var onLoggedIn: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(recorder: recorder, onLoggedIn: onLoggedIn) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()
        let ucc = WKUserContentController()
        ucc.addUserScript(WKUserScript(source: GounnRecorder.hookJS, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        ucc.add(context.coordinator, name: "rec")
        cfg.userContentController = ucc
        let web = WKWebView(frame: .zero, configuration: cfg)
        web.navigationDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.load(URLRequest(url: startURL))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "rec")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        private let recorder: GounnRecorder
        private let onLoggedIn: (() -> Void)?
        private var notified = false

        init(recorder: GounnRecorder, onLoggedIn: (() -> Void)?) {
            self.recorder = recorder
            self.onLoggedIn = onLoggedIn
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "rec", message.frameInfo.request.url?.host == GounnRecorder.host,
                  let d = message.body as? [String: Any],
                  let m = d["m"] as? String, let u = d["u"] as? String else { return }
            let status = (d["s"] as? NSNumber)?.intValue ?? 0
            let shape = d["t"] as? String ?? ""
            Task { @MainActor in self.recorder.record(method: m, rawURL: u, status: status, shape: shape) }
        }

        func webView(_ web: WKWebView, didFinish navigation: WKNavigation!) {
            guard let url = web.url, url.host == GounnRecorder.host else { return }
            Task { @MainActor in self.recorder.recordPage(url) }
            guard url.path.hasPrefix("/elk") else { return }
            web.evaluateJavaScript(GounnRecorder.outlineJS) { result, _ in
                if let text = result as? String {
                    Task { @MainActor in self.recorder.recordOutline(path: url.path, text: text) }
                }
            }
            if !notified, let onLoggedIn {
                notified = true
                onLoggedIn()
            }
        }
    }
}

struct GounnLoginSheet: View {
    @EnvironmentObject var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var recorder = GounnRecorder()

    var body: some View {
        NavigationStack {
            GounnWebView(startURL: URL(string: "https://edu.gounn.ru/login/")!, recorder: recorder) {
                app.completeGounnLogin()
                dismiss()
            }
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle("Вход через Госуслуги")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Закрыть") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Я вошёл") { app.completeGounnLogin(); dismiss() }
                }
            }
        }
    }
}

struct GounnRecordScreen: View {
    @StateObject private var recorder = GounnRecorder()
    @State private var showReport = false

    var body: some View {
        VStack(spacing: 0) {
            Text("Открой «Оценки», «Расписание», «Задания» и другие разделы, затем нажми «Отчёт».")
                .font(.footnote).foregroundStyle(.secondary).padding(10)
            GounnWebView(startURL: URL(string: "https://edu.gounn.ru/elk")!, recorder: recorder)
        }
        .navigationTitle("Запись структуры")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Отчёт") { showReport = true } } }
        .sheet(isPresented: $showReport) {
            NavigationStack {
                ScrollView {
                    Text(recorder.report).font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled).padding()
                }
                .navigationTitle("Отчёт")
                .toolbar { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: recorder.report) } }
            }
        }
    }
}
