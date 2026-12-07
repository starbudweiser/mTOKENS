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

/// Client du serveur MCP de wCLAUDE, le navigateur personnel où les comptes sont déjà connectés.
/// mTOKENS ne voit ni mot de passe ni cookie : il ouvre un onglet, lit son texte et le referme.
final class WClaude: @unchecked Sendable {
    static var command: String? {
        ["~/Applications/Applications Personnelles", "/Applications"]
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

    func read(_ recipe: Recipe) async -> Reading {
        guard let opened = await call("browser_tabs", ["action": "new", "url": recipe.url]),
              let range = opened.range(of: #"#\d+"#, options: .regularExpression), let tab = Int(opened[range].dropFirst()) else { return .unreadable }
        var reading = Reading.unreadable
        for _ in 0..<6 {
            try? await Task.sleep(for: .seconds(3))
            guard let text = await call("browser_page_text", ["tab": tab, "max_chars": 20000]) else { continue }
            let address = text.prefix { $0 != "\n" }      // « Tab #n: titre — adresse »
            if address.range(of: #"/(auth|login|sign-?in|logout)|accounts\.google\.com|auth\."#, options: .regularExpression) != nil {
                reading = .signIn
            } else if let found = extract(text, recipe) {
                reading = .balance(found.value, found.total)
                break
            }
        }
        _ = await call("browser_tabs", ["action": "close", "tab": tab])
        return reading
    }

    /// Ouvre la page dans wCLAUDE pour que la personne s'y connecte.
    func show(_ url: String) async { _ = await call("browser_tabs", ["action": "new", "url": url]) }
}
