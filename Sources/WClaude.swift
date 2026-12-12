import Foundation

/// Ce qu'il faut lire sur chaque plateforme. `pattern` : un groupe = solde ; deux groupes = restant / total,
/// ou consommé / total quand `countsUsed`.
struct Recipe {
    var url: String
    var pattern: String
    var countsUsed = false
    var unit = ""
    var low: Double = 100       // sans total : alerte sous ce montant
}

let recipes: [String: Recipe] = [
    "HeyGen": Recipe(url: "https://app.heygen.com/settings?nav=Usage+%26+History",
                     pattern: #"Generate Looks\s+[^\d]*(\d+)\s*/\s*(\d+)"#, countsUsed: true),
    "Google IA": Recipe(url: "https://one.google.com/ai/activity",
                        pattern: #"(?:Crédits d.IA|AI credits)\s*\n\s*(\d[\d \u00a0\u202f.,]*)\s*\n"#),
    "Higgsfield": Recipe(url: "https://higgsfield.ai/me/settings/subscription",
                         pattern: #"Monthly credits left\s+(\d+)\s*/\s*(\d+)"#),
    "Un.tablo": Recipe(url: "https://untablo.com/app/credits",
                       pattern: #"(?:SOLDE TOTAL|TOTAL BALANCE)\s+(\d[\d \u00a0\u202f,]*)"#),
    "Jev": Recipe(url: "https://console.typesafe.ai/home",
                  pattern: #"Balance\s+\$\s*(\d[\d.,]*)"#, unit: "$", low: 5),
]

/// Premier nombre d'un texte : « 1 234 », « 1,234 », « 12,50 ».
func parseNumber(_ text: String) -> Double? {
    var s = text.filter { $0.isNumber || $0 == "." || $0 == "," }
    while let last = s.last, last == "," || last == "." { s.removeLast() }
    if s.range(of: #"^\d{1,3}([.,]\d{3})+$"#, options: .regularExpression) != nil { s.removeAll { $0 == "," || $0 == "." } }
    else { s = s.replacingOccurrences(of: ",", with: ".") }
    return Double(s)
}

/// Solde (et total quand la page le donne) tiré du texte d'une page.
func extract(_ text: String, _ recipe: Recipe) -> (value: Double, total: Double?)? {
    guard let regex = try? NSRegularExpression(pattern: recipe.pattern, options: .caseInsensitive),
          let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
    let groups = (1..<match.numberOfRanges).compactMap { Range(match.range(at: $0), in: text).map { String(text[$0]) } }.compactMap(parseNumber)
    if groups.count == 2 { return (recipe.countsUsed ? max(0, groups[1] - groups[0]) : groups[0], groups[1]) }
    return groups.first.map { ($0, nil) }
}

enum Reading { case balance(Double, Double?), signIn, unreadable }
enum PageResult { case text(String), signIn, unreadable }

/// D'où viennent les pages : wCLAUDE s'il est installé, sinon le navigateur intégré à mTOKENS.
protocol PageSource {
    func page(_ url: String, until ready: @escaping (String) -> Bool) async -> PageResult
}

func looksLikeSignIn(_ address: String) -> Bool {
    address.range(of: #"/(auth|login|logout|sign-?in|signin)|accounts\.google\.com|//auth\."#, options: .regularExpression) != nil
}

/// Lit une plateforme avec la source donnée.
func read(_ recipe: Recipe, via source: PageSource) async -> Reading {
    switch await source.page(recipe.url, until: { extract($0, recipe) != nil }) {
    case .text(let text): return extract(text, recipe).map { .balance($0.value, $0.total) } ?? .unreadable
    case .signIn: return .signIn
    case .unreadable: return .unreadable
    }
}

/// Source de pages à utiliser maintenant, et de quoi la refermer.
@MainActor
func pageSource() async -> (source: PageSource, close: () -> Void) {
    if let browser = WClaude(), await browser.start() { return (browser, { browser.close() }) }
    return (EmbeddedBrowser.shared, {})
}

/// Client du serveur MCP de wCLAUDE, le navigateur personnel où les comptes sont déjà connectés.
/// mTOKENS ne voit ni mot de passe ni cookie : il ouvre un onglet, lit son texte et le referme.
final class WClaude: @unchecked Sendable, PageSource {
    static var command: String? {
        if ProcessInfo.processInfo.environment["MTOKENS_NO_WCLAUDE"] != nil { return nil }      // essai du navigateur intégré
        return ["~/Applications/Applications Personnelles", "/Applications"]
            .map { NSString(string: $0 + "/wCLAUDE.app/Contents/Resources/app/app/bin/wclaude-mcp").expandingTildeInPath }
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private let process = Process(), input = Pipe(), output = Pipe()
    private var lines: AsyncLineSequence<FileHandle.AsyncBytes>.AsyncIterator
    private var id = 0

    init?() {
        guard let command = Self.command else { return nil }
        process.executableURL = URL(fileURLWithPath: command)
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        lines = output.fileHandleForReading.bytes.lines.makeAsyncIterator()
        guard (try? process.run()) != nil else { return nil }
    }

    func close() { process.terminate() }

    private func send(_ message: [String: Any]) {
        guard var data = try? JSONSerialization.data(withJSONObject: message) else { return }
        data.append(0x0a)
        try? input.fileHandleForWriting.write(contentsOf: data)
    }

    private func request(_ method: String, _ params: [String: Any]) async -> [String: Any]? {
        id += 1
        let wanted = id
        send(["jsonrpc": "2.0", "id": wanted, "method": method, "params": params])
        // Une réponse qui ne vient pas ne doit pas bloquer l'appli.
        let watchdog = DispatchWorkItem { [process] in process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 60, execute: watchdog)
        defer { watchdog.cancel() }
        while let line = try? await lines.next() {
            if let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
               (object["id"] as? Int) == wanted { return object["result"] as? [String: Any] }
        }
        return nil
    }

    func start() async -> Bool {
        let info: [String: Any] = ["protocolVersion": "2025-06-18", "capabilities": [String: Any](),
                                   "clientInfo": ["name": "mTOKENS", "version": "0.1"]]
        guard await request("initialize", info) != nil else { return false }
        send(["jsonrpc": "2.0", "method": "notifications/initialized"])
        return true
    }

    private func call(_ tool: String, _ arguments: [String: Any]) async -> String? {
        guard let result = await request("tools/call", ["name": tool, "arguments": arguments]),
              (result["isError"] as? Bool) != true, let content = result["content"] as? [[String: Any]] else { return nil }
        return content.compactMap { $0["text"] as? String }.joined(separator: "\n")
    }

    /// Texte de la page, relu jusqu'à ce que `ready` l'accepte.
    func page(_ url: String, until ready: @escaping (String) -> Bool) async -> PageResult {
        guard let opened = await call("browser_tabs", ["action": "new", "url": url]),
              let range = opened.range(of: #"#\d+"#, options: .regularExpression), let tab = Int(opened[range].dropFirst()) else { return .unreadable }
        var result = PageResult.unreadable
        for _ in 0..<6 {
            try? await Task.sleep(for: .seconds(3))
            guard let text = await call("browser_page_text", ["tab": tab, "max_chars": 20000]) else { continue }
            let address = text.prefix { $0 != "\n" }      // « Tab #n: titre — adresse »
            if looksLikeSignIn(String(address)) { result = .signIn; break }
            if ready(text) { result = .text(text); break }
        }
        _ = await call("browser_tabs", ["action": "close", "tab": tab])
        return result
    }

    /// Ouvre la page dans wCLAUDE pour que la personne s'y connecte.
    func show(_ url: String) async { _ = await call("browser_tabs", ["action": "new", "url": url]) }
}

/// Quota Claude lu sur claude.ai/settings/usage : sans jeton, donc sans expiration (la session web se renouvelle seule).
enum ClaudeWeb {
    static let url = "https://claude.ai/settings/usage"

    private static func nextReset(weekday: String?, hour: Int, minute: Int) -> Date? {
        let cal = Calendar.current
        var parts = DateComponents(hour: hour, minute: minute)
        if let weekday {
            let names = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi",
                         "sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
            guard let i = names.firstIndex(of: weekday.lowercased()) else { return nil }
            parts.weekday = i % 7 + 1
        }
        return cal.nextDate(after: Date(), matching: parts, matchingPolicy: .nextTime)
    }

    private static func match(_ pattern: String, in text: String) -> [String]? {
        guard let r = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let m = r.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<m.numberOfRanges).map { Range(m.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
    }

    static func parse(_ text: String, config: Config) -> [Meter] {
        var meters: [Meter] = []
        // Page en français ou en anglais : « Réinitialisation à 20:00 » / « Resets at 8:00 PM ».
        if let g = match(#"(?:Session actuelle|Current session)[\s\S]*?(?:Réinitialisation à|Resets? at)\s*(\d{1,2})[:h](\d{2})\s*(AM|PM)?[\s\S]*?(\d+)\s*%"#, in: text),
           let hour = Int(g[0]), let minute = Int(g[1]), let used = Double(g[3]) {
            let h = g[2].uppercased() == "PM" && hour < 12 ? hour + 12 : hour
            meters.append(Pace.window(label: "5 h", initial: "s", used: used, resetsAt: nextReset(weekday: nil, hour: h, minute: minute), span: 5 * 3600, config: config))
        }
        if let g = match(#"(?:Cette semaine|This week)[\s\S]*?(?:Réinitialisation le|Resets?(?: on)?)\s*(\p{L}+)\s*(\d{1,2})[:h](\d{2})\s*(AM|PM)?[\s\S]*?(\d+)\s*%"#, in: text),
           let hour = Int(g[1]), let minute = Int(g[2]), let used = Double(g[4]) {
            let h = g[3].uppercased() == "PM" && hour < 12 ? hour + 12 : hour
            meters.append(Pace.window(label: L.t("week"), initial: "w", used: used, resetsAt: nextReset(weekday: g[0], hour: h, minute: minute), span: 7 * 86_400, config: config))
        }
        return meters
    }

    @MainActor
    static func report(_ config: Config) async -> ProviderReport? {
        let (source, close) = await pageSource()
        defer { close() }
        var report = ProviderReport(id: "claude", name: "Claude", letter: "C", color: 0xd97757,
                                    plan: UserDefaults.standard.string(forKey: "claude.plan") ?? "", meters: [])
        switch await source.page(url, until: { !parse($0, config: config).isEmpty }) {
        case .signIn: report.note = L.t("claudeweb")
        case .unreadable: return nil
        case .text(let text):
            report.meters = parse(text, config: config)
            if report.meters.isEmpty { report.note = L.t("error", "format") }
        }
        return report
    }
}
