import Foundation

struct FetchError: Error { var message: String }

enum Fetch {
    /// Lecture seule du Trousseau par /usr/bin/security : le jeton reste en mémoire.
    static func keychain(_ service: String, account: String? = nil) -> String? {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        p.arguments = ["find-generic-password", "-s", service] + (account.map { ["-a", $0] } ?? []) + ["-w"]
        p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return p.terminationStatus == 0 && !text.isEmpty ? text : nil
    }

    static func envKey(_ name: String, file: String) -> String? {
        if let v = ProcessInfo.processInfo.environment[name], !v.isEmpty { return v }
        let path = NSString(string: file).expandingTildeInPath
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        for line in text.split(separator: "\n") where line.hasPrefix(name + "=") {
            return line.dropFirst(name.count + 1).trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
        }
        return nil
    }

    static func json(_ url: String, headers: [String: String], body: [String: Any]? = nil) async throws -> [String: Any] {
        var r = URLRequest(url: URL(string: url)!, timeoutInterval: 20)
        for (k, v) in headers { r.setValue(v, forHTTPHeaderField: k) }
        if let body {
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: r)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200, let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw FetchError(message: code == 401 || code == 403 ? L.t("login") : L.t("error", "HTTP \(code)"))
        }
        return object
    }

    static func date(_ text: Any?) -> Date? {
        guard var s = text as? String else { return nil }
        s = s.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
        return ISO8601DateFormatter().date(from: s)
    }
}

enum Claude {
    static func report(_ config: Config) async -> ProviderReport? {
        // Jeton de Claude Code d'abord (rapide) ; expiré ou absent : la page d'usage de claude.ai, lue dans wCLAUDE.
        let token = await viaToken(config)
        if let token, !token.meters.isEmpty { return token }
        // Page illisible : garder la section et son message, sinon le panneau annonce « tout va bien » sans avoir lu Claude.
        return await ClaudeWeb.report(config) ?? token
    }

    private static func viaToken(_ config: Config) async -> ProviderReport? {
        guard let raw = Fetch.keychain("Claude Code-credentials"),
              let root = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any],
              let oauth = root["claudeAiOauth"] as? [String: Any], let token = oauth["accessToken"] as? String else { return nil }
        let plan = (oauth["subscriptionType"] as? String ?? "").uppercased()
        if !plan.isEmpty { UserDefaults.standard.set(plan, forKey: "claude.plan") }
        var report = ProviderReport(id: "claude", name: "Claude", letter: "C", color: 0xd97757, plan: plan, meters: [])
        do {
            let usage = try await Fetch.json("https://api.anthropic.com/api/oauth/usage",
                                             headers: ["Authorization": "Bearer \(token)", "anthropic-beta": "oauth-2025-04-20"])
            for (key, label, initial, span) in [("five_hour", "5 h", "s", 5 * 3600.0), ("seven_day", L.t("week"), "w", 7 * 86_400.0)] {
                guard let block = usage[key] as? [String: Any], let used = (block["utilization"] as? NSNumber)?.doubleValue else { continue }
                report.meters.append(Pace.window(label: label, initial: initial, used: used,
                                                 resetsAt: Fetch.date(block["resets_at"]), span: span, config: config))
            }
        } catch { report.note = (error as? FetchError)?.message ?? L.t("error", error.localizedDescription) }
        return report
    }
}

/// Point d'accès non documenté, avec le jeton qu'Antigravity range dans le Trousseau (jamais rafraîchi ici).
enum Antigravity {
    static func report(_ config: Config) async -> ProviderReport? {
        guard var raw = Fetch.keychain("gemini", account: "antigravity") else { return nil }
        if raw.hasPrefix("go-keyring-base64:"), let d = Data(base64Encoded: String(raw.dropFirst(18))) { raw = String(decoding: d, as: UTF8.self) }
        guard let root = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any],
              let stored = root["token"] as? [String: Any], let token = stored["access_token"] as? String else { return nil }
        var report = ProviderReport(id: "antigravity", name: "Antigravity", letter: "A", color: 0x4285f4, plan: "GEMINI", meters: [])
        // Connexion illisible : la section disparaît, les crédits Google IA couvrent le dépassement d'Antigravity.
        if let expiry = Fetch.date(stored["expiry"]), expiry < Date() { return nil }
        do {
            let headers = ["Authorization": "Bearer \(token)", "User-Agent": "antigravity"]
            let base = "https://cloudcode-pa.googleapis.com/v1internal:"
            let assist = try await Fetch.json(base + "loadCodeAssist", headers: headers, body: ["metadata": ["ideType": "ANTIGRAVITY"]])
            let project = assist["cloudaicompanionProject"] as? String
            let quota = try await Fetch.json(base + "retrieveUserQuotaSummary", headers: headers, body: project.map { ["project": $0] } ?? [:])
            report.meters = Array(buckets(quota, name: "", config: config).prefix(4))
            if report.meters.isEmpty { report.note = L.t("error", "format") }
        } catch { report.note = (error as? FetchError)?.message ?? L.t("error", error.localizedDescription) }
        return report
    }

    private static func buckets(_ value: Any, name: String, config: Config) -> [Meter] {
        if let list = value as? [Any] { return list.flatMap { buckets($0, name: name, config: config) } }
        guard let d = value as? [String: Any] else { return [] }
        let label = (d["displayName"] ?? d["modelId"] ?? d["bucketId"]) as? String ?? name
        if let left = (d["remainingFraction"] as? NSNumber)?.doubleValue {
            let reset = Fetch.date(d["resetTime"])
            let weekly = (reset?.timeIntervalSinceNow ?? 0) > 86_400
            return [Pace.window(label: label, initial: weekly ? "w" : "s", used: (1 - left) * 100, resetsAt: reset,
                                span: weekly ? 7 * 86_400 : 5 * 3600, config: config)]
        }
        return d.values.flatMap { buckets($0, name: label, config: config) }
    }
}

enum Credits {
    static func report(_ config: Config) async -> ProviderReport {
        var meters: [Meter] = []
        if let key = Fetch.keychain("com.starbudweiser.mTOKENS", account: "elevenlabs") ?? Fetch.envKey("ELEVENLABS_API_KEY", file: "~/.config/elevenlabs/.env") {
            do {
                let s = try await Fetch.json("https://api.elevenlabs.io/v1/user/subscription", headers: ["xi-api-key": key])
                let count = (s["character_count"] as? NSNumber)?.doubleValue ?? 0
                let limit = (s["character_limit"] as? NSNumber)?.doubleValue ?? 0
                let reset = (s["next_character_count_reset_unix"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
                if limit > 0 {
                    let left = max(0, (limit - count) / limit * 100)
                    meters.append(balance("ElevenLabs", remaining: limit - count, percent: left, value: "\(Int(left.rounded())) %",
                                          fallback: reset.map { Pace.resetText($0) }, config: config))
                }
            } catch { meters.append(missing("ElevenLabs", "!")) }
        }
        for p in config.platforms {
            guard let v = p.value else { meters.append(missing(p.name, L.t(p.signIn ? "toconnect" : "unreadable"))); continue }
            let when = p.signIn ? L.t("toconnect") : Pace.resetText(Date(timeIntervalSince1970: p.updated))
            if let total = p.total, total > 0 {
                meters.append(balance(p.name, remaining: v, percent: min(100, v / total * 100), value: "\(Int(v))/\(Int(total))", fallback: when, config: config))
            } else {
                // Sans total connu, pas de barre : seul le montant compte.
                let recipe = recipes[p.name]
                let value = recipe?.unit == "$" ? String(format: "%.2f $", locale: Locale(identifier: L.lang), v) : "\(Int(v))"
                meters.append(Meter(label: p.name, value: value, detail: when, level: v < (recipe?.low ?? 100) ? .warn : .ok))
            }
        }
        return ProviderReport(id: "credits", name: L.t("credits"), letter: "$", color: 0x6467f2, plan: L.t("balances"), meters: meters)
    }

    private static func missing(_ name: String, _ detail: String) -> Meter {
        Meter(label: name, value: "—", detail: detail, level: .unknown)
    }

    /// Autonomie estimée d'après la baisse observée sur les 7 derniers jours (au moins 6 h de recul).
    private static func balance(_ name: String, remaining: Double, percent: Double, value: String, fallback: String?, config: Config) -> Meter {
        let key = "history." + name, now = Date().timeIntervalSince1970
        var history = (UserDefaults.standard.array(forKey: key) as? [[Double]] ?? []).filter { now - $0[0] < 7 * 86_400 }
        if let last = history.last, remaining > last[1] { history = [] }      // recharge
        history.append([now, remaining])
        UserDefaults.standard.set(history, forKey: key)
        var days: Double?
        if let first = history.first, now - first[0] > 6 * 3600, first[1] > remaining {
            days = remaining / ((first[1] - remaining) / ((now - first[0]) / 86_400))
        }
        let level: Level = (days.map { $0 < config.lowDays } ?? false) || percent < 10 ? .over : percent < 25 ? .warn : .ok
        return Meter(label: name, bar: percent, value: value, detail: days.map { L.t("days", Int($0.rounded())) } ?? fallback ?? "—", level: level)
    }
}
