import AppKit
import SwiftUI
import WebKit

private let safari = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

@MainActor
private func makeWebView(_ frame: NSRect) -> WKWebView {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .default()      // la session reste, propre à mTOKENS
    let view = WKWebView(frame: frame, configuration: config)
    view.customUserAgent = safari
    return view
}

/// Navigateur intégré, pour qui n'a pas wCLAUDE : lit les pages sans fenêtre, avec les sessions ouvertes dans « Se connecter ».
@MainActor
final class EmbeddedBrowser: PageSource {
    static let shared = EmbeddedBrowser()

    func page(_ url: String, until ready: @escaping (String) -> Bool) async -> PageResult {
        guard let target = URL(string: url) else { return .unreadable }
        let view = makeWebView(NSRect(x: 0, y: 0, width: 1280, height: 900))
        view.load(URLRequest(url: target))
        for _ in 0..<14 {
            try? await Task.sleep(for: .seconds(2))
            if let address = view.url?.absoluteString, looksLikeSignIn(address) { return .signIn }
            if let text = try? await view.evaluateJavaScript("document.body ? document.body.innerText : ''") as? String, ready(text) { return .text(text) }
        }
        if let address = view.url?.absoluteString, looksLikeSignIn(address) { return .signIn }
        return .unreadable
    }
}

/// Fenêtre de connexion : la personne s'identifie elle-même, mTOKENS ne voit ni mot de passe ni saisie.
@MainActor
final class SignInWindow: NSObject, ObservableObject, WKUIDelegate, WKNavigationDelegate {
    let view = makeWebView(NSRect(x: 0, y: 0, width: 1000, height: 640))
    @Published var address: String
    @Published var loading = false
    @Published var status = L.t("signin.hint")
    private var window: NSWindow?
    private var popups: [NSWindow] = []
    private let name: String
    private let onClose: () -> Void

    init(name: String, url: String, onClose: @escaping () -> Void) {
        self.name = name
        self.address = url
        self.onClose = onClose
        super.init()
        view.uiDelegate = self
        view.navigationDelegate = self
    }

    func show() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 720), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = L.name(name)
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: SignInView(c: self))
        w.center()
        w.present()
        window = w
        go()
    }

    func go() {
        let text = address.contains("://") ? address : "https://" + address
        if let url = URL(string: text), url.host != nil { view.load(URLRequest(url: url)) }
    }

    func done() { window?.close(); onClose() }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { loading = true }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
        if let url = webView.url { address = url.absoluteString }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(error) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }
    private func failed(_ error: Error) {
        loading = false
        if (error as NSError).code != NSURLErrorCancelled { status = L.t("error", error.localizedDescription) }
    }

    // Les connexions Google, Apple… s'ouvrent dans une fenêtre fille : elles répondent à la page d'origine (window.opener).
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let child = WKWebView(frame: NSRect(x: 0, y: 0, width: 520, height: 680), configuration: configuration)
        child.customUserAgent = webView.customUserAgent
        child.uiDelegate = self
        let w = NSWindow(contentRect: child.frame, styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = name
        w.isReleasedWhenClosed = false
        w.contentView = child
        w.center()
        w.present()
        popups.append(w)
        return child
    }

    func webViewDidClose(_ webView: WKWebView) {
        webView.window?.close()
        popups.removeAll { $0.contentView === webView }
    }
}

private struct WebHost: NSViewRepresentable {
    let view: WKWebView
    func makeNSView(context: Context) -> WKWebView { view }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}

private struct SignInView: View {
    @ObservedObject var c: SignInWindow
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { c.view.goBack() } label: { Image(systemName: "chevron.left") }
                TextField("", text: $c.address).onSubmit { c.go() }
            }.padding(8)
            ZStack {
                WebHost(view: c.view)
                if c.loading { ProgressView().controlSize(.large) }
            }
            HStack(spacing: 8) {
                Text(c.status).font(.system(size: 12)).lineLimit(2)
                Spacer()
                Button(L.t("signin.done")) { c.done() }.buttonStyle(.borderedProminent)
            }.padding(8)
        }
    }
}
