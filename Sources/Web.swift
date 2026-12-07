import AppKit
import SwiftUI
import WebKit

private let safari = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
private let startPages = ["HeyGen": "https://app.heygen.com", "Higgsfield": "https://higgsfield.ai", "Flow": "https://labs.google/fx/tools/flow"]

/// Premier nombre d'un texte : « 1 234 », « 1,234 », « 12,50 », « 440 credits ».
func parseNumber(_ text: String) -> Double? {
    guard let r = text.range(of: #"\d[\d\s.,\u{00a0}\u{202f}]*"#, options: .regularExpression) else { return nil }
    var s = String(text[r]).filter { !$0.isWhitespace }
    while let last = s.last, last == "," || last == "." { s.removeLast() }
    if s.range(of: #"^\d{1,3}([.,]\d{3})+$"#, options: .regularExpression) != nil { s.removeAll { $0 == "," || $0 == "." } }
    else if let cut = s.lastIndex(where: { $0 == "," || $0 == "." }) {
        s = s[..<cut].filter(\.isNumber) + "." + s[s.index(after: cut)...]
    }
    return Double(s)
}

@MainActor
private func makeWebView(_ frame: NSRect) -> WKWebView {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .default()      // la session reste, propre à mTOKENS
    let view = WKWebView(frame: frame, configuration: config)
    view.customUserAgent = safari
    return view
}

/// Relit en arrière-plan le solde d'une page, au sélecteur mémorisé. Aucune fenêtre.
@MainActor
enum WebReader {
    static func read(_ platform: Platform) async -> Double? {
        guard !platform.selector.isEmpty, let url = URL(string: platform.url) else { return nil }
        let view = makeWebView(NSRect(x: 0, y: 0, width: 1280, height: 900))
        view.load(URLRequest(url: url))
        let selector = String(decoding: (try? JSONEncoder().encode(platform.selector)) ?? Data(), as: UTF8.self)
        for _ in 0..<20 {
            try? await Task.sleep(for: .seconds(1.5))
            if let text = try? await view.evaluateJavaScript("document.querySelector(\(selector))?.innerText || ''") as? String,
               let value = parseNumber(text) { return value }
        }
        return nil
    }
}

@MainActor
final class ConnectController: NSObject, ObservableObject, WKUIDelegate {
    let name: String
    let view = makeWebView(.zero)
    @Published var address: String
    @Published var manual = ""
    @Published var status = L.t("web.how")
    private let store: Store
    private var window: NSWindow?

    init(name: String, store: Store) {
        self.name = name
        self.store = store
        let saved = store.config.platforms.first { $0.name == name }?.url ?? ""
        address = saved.isEmpty ? startPages[name] ?? "https://" : saved
        super.init()
        view.uiDelegate = self
    }

    func show() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 720), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = name
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: ConnectView(c: self))
        w.center()
        w.present()
        window = w
        go()
    }

    func go() {
        let text = address.contains("://") ? address : "https://" + address
        if let url = URL(string: text), url.host != nil { view.load(URLRequest(url: url)) }
    }

    // Les fenêtres de connexion (OAuth) s'ouvrent dans la même vue.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil { webView.load(action.request) }
        return nil
    }

    func readSelection() {
        let js = """
        (() => { const s = getSelection(); if (!s.rangeCount || !s.toString().trim()) return null;
        let e = s.anchorNode; if (e.nodeType !== 1) e = e.parentElement; const text = e.innerText; const path = [];
        while (e && e !== document.body) { if (e.id && !/\\d{3,}|:/.test(e.id)) { path.unshift('#' + CSS.escape(e.id)); break; }
        let i = 1, p = e; while ((p = p.previousElementSibling)) if (p.tagName === e.tagName) i++;
        path.unshift(e.tagName.toLowerCase() + ':nth-of-type(' + i + ')'); e = e.parentElement; }
        return [path.join(' > '), text, s.toString()]; })()
        """
        view.evaluateJavaScript(js) { [weak self] result, _ in
            guard let self else { return }
            guard let r = result as? [String], r.count == 3, let value = parseNumber(r[2]) else { self.status = L.t("web.none"); return }
            // Le sélecteur n'est gardé que si la relecture de l'élément redonne bien ce nombre.
            self.save(value, url: self.view.url?.absoluteString ?? self.address, selector: parseNumber(r[1]) == value ? r[0] : "")
        }
    }

    func saveManual() {
        guard let value = parseNumber(manual) else { status = L.t("web.none"); return }
        save(value, url: view.url?.absoluteString ?? "", selector: "")
    }

    private func save(_ value: Double, url: String, selector: String) {
        guard let i = store.config.platforms.firstIndex(where: { $0.name == name }) else { return }
        var p = store.config.platforms[i]
        p.url = url; p.selector = selector; p.value = value
        p.peak = max(value, p.peak); p.updated = Date().timeIntervalSince1970
        store.config.platforms[i] = p
        status = L.t("web.saved", "\(Int(value))")
        store.onRefresh()
    }
}

private struct WebHost: NSViewRepresentable {
    let view: WKWebView
    func makeNSView(context: Context) -> WKWebView { view }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

private struct ConnectView: View {
    @ObservedObject var c: ConnectController
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("‹") { c.view.goBack() }
                TextField("", text: $c.address).onSubmit { c.go() }
            }.padding(8)
            WebHost(view: c.view)
            HStack(spacing: 8) {
                Text(c.status).font(F(12)).lineLimit(2)
                Spacer()
                TextField(L.t("web.manual"), text: $c.manual).frame(width: 150).onSubmit { c.saveManual() }
                Button(L.t("save")) { c.saveManual() }
                Button(L.t("web.read")) { c.readSelection() }.buttonStyle(.borderedProminent)
            }.padding(8)
        }
    }
}
