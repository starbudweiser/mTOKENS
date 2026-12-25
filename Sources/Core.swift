import Foundation

enum Level: Int { case ok, warn, over, unknown }

/// Une ligne du panneau : fenêtre de quota (avec cible) ou solde de crédits.
struct Meter {
    var label: String
    var used: Double?          // % consommé (quota)
    var target: Double?        // % attendu à rythme égal
    var bar: Double?           // % rempli de la barre
    var value: String
    var detail: String         // reset ou autonomie
    var level: Level
    var initial: String = ""
    var resetsAt: Date?
}

struct ProviderReport {
    var id: String
    var name: String
    var letter: String
    var color: UInt32
    var plan: String
    var meters: [Meter]
    var note: String? = nil
}

/// Dernier solde lu d'une plateforme.
struct Platform: Codable {
    var name: String
    var value: Double?
    var total: Double?
    var updated: Double = 0
    var signIn = false
}

struct Config: Codable {
    static let platformNames = ["Google IA", "HeyGen", "Higgsfield", "Un.tablo", "Jev"]
    var refreshMinutes: Double = 10
    var alertPercent: Double = 80
    var lowDays: Double = 3
    var alertsEnabled = true
    var workHoursEnabled = false
    var workDays = [2, 3, 4, 5, 6]     // 1 = dimanche
    var workStart = 9.0
    var workEnd = 19.0
    var theme = "dark"                 // dark, light, system
    var readableFont = false
    var textSize = 1.0
    var zoom = 1.0
    var autoInstall = false
    var showCard = false
    var cardFloating = false
    var platforms = Config.platformNames.map { Platform(name: $0) }

    static var folder: URL {
        let name = (Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev") ? "mTOKENS Dev" : "mTOKENS"
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(name)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    static var file: URL { folder.appendingPathComponent("config.json") }

    /// Le fichier se superpose aux valeurs par défaut : un réglage ajouté plus tard ne fait pas perdre les autres.
    static func load() -> Config {
        guard let data = try? Data(contentsOf: file), let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let base = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(Config())) as? [String: Any],
              let merged = try? JSONSerialization.data(withJSONObject: base.merging(saved) { $1 }),
              var config = try? JSONDecoder().decode(Config.self, from: merged) else { return Config() }
        config.platforms = platformNames.map { name in config.platforms.first { $0.name == name } ?? Platform(name: name) }
        return config
    }

    func save() {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(self).write(to: Config.file, options: .atomic)
    }
}

enum Pace {
    static func workSeconds(from a: Date, to b: Date, _ c: Config) -> Double {
        let cal = Calendar.current
        var total = 0.0, day = cal.startOfDay(for: a)
        while day < b {
            if c.workDays.contains(cal.component(.weekday, from: day)) {
                let s = max(a, day.addingTimeInterval(c.workStart * 3600)), e = min(b, day.addingTimeInterval(c.workEnd * 3600))
                total += max(0, e.timeIntervalSince(s))
            }
            day = cal.date(byAdding: .day, value: 1, to: day)!
        }
        return total
    }

    static func isWorking(_ now: Date, _ c: Config) -> Bool {
        let cal = Calendar.current
        let hour = now.timeIntervalSince(cal.startOfDay(for: now)) / 3600
        return c.workDays.contains(cal.component(.weekday, from: now)) && hour >= c.workStart && hour < c.workEnd
    }

    /// Part de la fenêtre qui devrait être consommée maintenant (0...100).
    static func target(resetsAt: Date, span: TimeInterval, now: Date, config c: Config) -> Double {
        let start = resetsAt.addingTimeInterval(-span)
        if c.workHoursEnabled, isWorking(now, c) {
            let total = workSeconds(from: start, to: resetsAt, c)
            if total > 0 { return min(100, max(0, workSeconds(from: start, to: now, c) / total * 100)) }
        }
        return min(100, max(0, now.timeIntervalSince(start) / span * 100))
    }

    static func level(used: Double, target: Double?) -> Level {
        if used > 90 { return .over }
        guard let target, target > 0 else { return .ok }
        let ratio = used / target
        return ratio > 1.5 ? .over : ratio > 1 ? .warn : .ok
    }

    static func window(label: String, initial: String, used: Double, resetsAt: Date?, span: TimeInterval, config: Config) -> Meter {
        let t = resetsAt.map { target(resetsAt: $0, span: span, now: Date(), config: config) }
        return Meter(label: label, used: used, target: t, bar: used, value: "\(Int(used.rounded())) %",
                     detail: resetsAt.map { resetText($0) } ?? "—", level: level(used: used, target: t),
                     initial: initial, resetsAt: resetsAt)
    }

    static func resetText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: L.lang)
        // Écart absolu : un solde lu il y a trois jours doit montrer son jour, pas seulement l'heure.
        let gap = abs(date.timeIntervalSinceNow)
        f.dateFormat = gap < 86_400 ? "HH:mm" : gap < 6 * 86_400 ? "EEE HH:mm" : "d MMM"
        return f.string(from: date)
    }
}

enum L {
    static let lang: String = {
        let code = ProcessInfo.processInfo.environment["MTOKENS_LANG"] ?? String((Locale.preferredLanguages.first ?? "en").prefix(2))
        return ["fr", "en", "es", "it"].contains(code) ? code : "en"
    }()
    private static let table: [String: [String]] = [   // fr, en, es, it
        "set.title": ["Réglages", "Settings", "Ajustes", "Impostazioni"],
        "p.general": ["Général", "General", "General", "Generale"],
        "p.look": ["Apparence", "Appearance", "Apariencia", "Aspetto"],
        "p.hours": ["Heures de travail", "Working hours", "Horario de trabajo", "Orario di lavoro"],
        "p.alerts": ["Alertes", "Alerts", "Avisos", "Avvisi"],
        "login.item": ["Ouvrir à la connexion", "Open at login", "Abrir al iniciar sesión", "Apri all'accesso"],
        "every": ["Actualiser toutes les", "Refresh every", "Actualizar cada", "Aggiorna ogni"],
        "minutes": ["%d min", "%d min", "%d min", "%d min"],
        "card": ["Afficher la carte de bureau", "Show the desktop card", "Mostrar la tarjeta de escritorio", "Mostra la scheda sulla scrivania"],
        "floating": ["Garder la carte au premier plan", "Keep the card in front", "Mantener la tarjeta delante", "Tieni la scheda in primo piano"],
        "autoinstall": ["Installer les mises à jour automatiquement", "Install updates automatically", "Instalar actualizaciones automáticamente", "Installa gli aggiornamenti automaticamente"],
        "check": ["Rechercher les mises à jour…", "Check for updates…", "Buscar actualizaciones…", "Cerca aggiornamenti…"],
        "theme": ["Thème", "Theme", "Tema", "Tema"],
        "dark": ["Sombre", "Dark", "Oscuro", "Scuro"],
        "light": ["Clair", "Light", "Claro", "Chiaro"],
        "auto": ["Auto", "Auto", "Auto", "Auto"],
        "readable": ["Police très lisible", "Highly readable font", "Fuente muy legible", "Carattere molto leggibile"],
        "textsize": ["Taille du texte", "Text size", "Tamaño del texto", "Dimensione del testo"],
        "uisize": ["Taille de l'interface", "Interface size", "Tamaño de la interfaz", "Dimensione dell'interfaccia"],
        "wh.on": ["Répartir le quota sur les heures de travail", "Spread the quota over working hours", "Repartir la cuota en el horario de trabajo", "Distribuisci la quota sull'orario di lavoro"],
        "wh.from": ["De", "From", "De", "Dalle"],
        "wh.to": ["À", "To", "A", "Alle"],
        "al.on": ["Envoyer des notifications", "Send notifications", "Enviar notificaciones", "Invia notifiche"],
        "al.threshold": ["Alerte de consommation à", "Usage alert at", "Aviso de consumo al", "Avviso di consumo al"],
        "al.days": ["Solde bas sous", "Low balance under", "Saldo bajo con menos de", "Saldo basso sotto"],
        "ndays": ["%d jours", "%d days", "%d días", "%d giorni"],
        "refresh": ["Actualiser les soldes", "Refresh balances", "Actualizar saldos", "Aggiorna saldi"],
        "platform": ["Plateforme", "Platform", "Plataforma", "Piattaforma"],
        "source": ["Source", "Source", "Origen", "Origine"],
        "balance": ["Solde", "Balance", "Saldo", "Saldo"],
        "src.api": ["Clé API", "API key", "Clave API", "Chiave API"],
        "src.web": ["Page web", "Web page", "Página web", "Pagina web"],
        "src.manual": ["Saisie", "Manual", "Manual", "Manuale"],
        "connect": ["Se connecter", "Sign in", "Conectar", "Accedi"],
        "editkey": ["Modifier la clé", "Edit key", "Editar clave", "Modifica chiave"],
        "enter": ["Saisir", "Enter", "Introducir", "Inserisci"],
        "web.hint": ["Les soldes sont lus automatiquement toutes les heures dans wCLAUDE, avec les comptes déjà connectés. Si une session a expiré, « Se connecter » ouvre la page dans wCLAUDE.", "Balances are read automatically every hour in wCLAUDE, using the accounts already signed in. If a session has expired, “Sign in” opens the page in wCLAUDE.", "Los saldos se leen automáticamente cada hora en wCLAUDE, con las cuentas ya conectadas. Si una sesión ha caducado, «Conectar» abre la página en wCLAUDE.", "I saldi vengono letti automaticamente ogni ora in wCLAUDE, con gli account già collegati. Se una sessione è scaduta, «Accedi» apre la pagina in wCLAUDE."],
        "web.hint.embedded": ["Les soldes sont lus automatiquement toutes les heures par mTOKENS, avec les comptes que tu y as connectés. Si une session a expiré, « Se connecter » ouvre la page dans une fenêtre de l'appli.", "Balances are read automatically every hour by mTOKENS, using the accounts you signed in to there. If a session has expired, “Sign in” opens the page in an app window.", "mTOKENS lee los saldos automáticamente cada hora, con las cuentas que hayas conectado en la app. Si una sesión ha caducado, «Conectar» abre la página en una ventana de la app.", "mTOKENS legge i saldi automaticamente ogni ora, con gli account che hai collegato nell'app. Se una sessione è scaduta, «Accedi» apre la pagina in una finestra dell'app."],
        "web.how": ["Va jusqu'au solde, sélectionne le nombre, puis clique sur « Lire cette sélection ».", "Go to the balance, select the number, then click “Read this selection”.", "Ve al saldo, selecciona el número y pulsa «Leer la selección».", "Vai al saldo, seleziona il numero e premi «Leggi la selezione»."],
        "web.read": ["Lire cette sélection", "Read this selection", "Leer la selección", "Leggi la selezione"],
        "web.none": ["Aucun nombre dans la sélection", "No number in the selection", "No hay número en la selección", "Nessun numero nella selezione"],
        "web.saved": ["Solde enregistré : %@", "Balance saved: %@", "Saldo guardado: %@", "Saldo salvato: %@"],
        "web.manual": ["ou saisir le solde", "or type the balance", "o escribe el saldo", "oppure digita il saldo"],
        "save": ["Enregistrer", "Save", "Guardar", "Salva"],
        "cancel": ["Annuler", "Cancel", "Cancelar", "Annulla"],
        "key": ["Clé API ElevenLabs", "ElevenLabs API key", "Clave API de ElevenLabs", "Chiave API ElevenLabs"],
        "ag.used": ["Quota consommé (%)", "Quota used (%)", "Cuota consumida (%)", "Quota consumata (%)"],
        "ag.reset": ["Réinitialisation", "Resets", "Reinicio", "Azzeramento"],
        "reread": ["à relire", "read again", "releer", "da rileggere"],
        "about.menu": ["À propos de mTOKENS", "About mTOKENS", "Acerca de mTOKENS", "Informazioni su mTOKENS"],
        "about.version": ["Version %@ (%@)", "Version %@ (%@)", "Versión %@ (%@)", "Versione %@ (%@)"],
        "about.tagline": ["Tes quotas et tes crédits d'IA dans la barre de menus. Fait partie du DESKTOP MAC TOOLKIT.", "Your AI quotas and credits in the menu bar. Part of the DESKTOP MAC TOOLKIT.", "Tus cuotas y créditos de IA en la barra de menús. Parte del DESKTOP MAC TOOLKIT.", "Le tue quote e i tuoi crediti IA nella barra dei menu. Parte del DESKTOP MAC TOOLKIT."],
        "about.authors": ["Stéphan (starbudweiser)", "Stéphan (starbudweiser)", "Stéphan (starbudweiser)", "Stéphan (starbudweiser)"],
        "about.license": ["Licence MIT", "MIT License", "Licencia MIT", "Licenza MIT"],
        "about.disclaimer": ["Sans lien avec les fournisseurs affichés.", "Not affiliated with the providers shown.", "Sin relación con los proveedores mostrados.", "Nessun legame con i fornitori mostrati."],
        "about.credit": ["Inspiré de Tokens on Track (gnibu).", "Inspired by Tokens on Track (gnibu).", "Inspirado en Tokens on Track (gnibu).", "Ispirato a Tokens on Track (gnibu)."],
        "about.support": ["Soutenir le projet", "Support the project", "Apoyar el proyecto", "Sostieni il progetto"],
        "week": ["semaine", "week", "semana", "settim."],
        "credits": ["Crédits", "Credits", "Créditos", "Crediti"],
        "balances": ["SOLDES", "BALANCES", "SALDOS", "SALDI"],
        "updated": ["Actualisé il y a %d min", "Updated %d min ago", "Actualizado hace %d min", "Aggiornato %d min fa"],
        "quit": ["Quitter mTOKENS", "Quit mTOKENS", "Salir de mTOKENS", "Esci da mTOKENS"],
        "ok": ["Dans les clous partout", "On track everywhere", "Todo según lo previsto", "Tutto in linea"],
        "hot": ["%@ %d %%, %@× la cible", "%@ %d %%, %@× target", "%@ %d %%, %@× el objetivo", "%@ %d %%, %@× l'obiettivo"],
        "full": ["%@ à %d %%", "%@ at %d %%", "%@ al %d %%", "%@ al %d %%"],
        "unread": ["Un quota n'a pas pu être lu", "A quota could not be read", "No se pudo leer una cuota", "Impossibile leggere una quota"],
        "loading": ["Lecture en cours…", "Reading…", "Leyendo…", "Lettura…"],
        "login": ["Connexion expirée : ouvre l'appli du fournisseur", "Session expired: open the provider's app", "Sesión caducada: abre la app del proveedor", "Sessione scaduta: apri l'app del fornitore"],
        "error": ["Lecture impossible (%@)", "Could not read (%@)", "No se pudo leer (%@)", "Lettura impossibile (%@)"],
        "claudeweb": ["Connexion à refaire : Réglages, Crédits, Claude", "Sign-in needed: Settings, Credits, Claude", "Conexión por rehacer: Ajustes, Créditos, Claude", "Accesso da rifare: Impostazioni, Crediti, Claude"],
        "signin.hint": ["Identifie-toi sur le site, puis clique sur « Terminé ». mTOKENS relit ensuite ton solde seul.", "Sign in on the site, then click “Done”. mTOKENS then reads your balance by itself.", "Inicia sesión en el sitio y pulsa «Listo». mTOKENS leerá después tu saldo solo.", "Accedi al sito, poi premi «Fatto». mTOKENS leggerà poi da solo il saldo."],
        "signin.done": ["Terminé", "Done", "Listo", "Fatto"],
        "viawc": ["wCLAUDE", "wCLAUDE", "wCLAUDE", "wCLAUDE"],
        "signin": ["Se connecter", "Sign in", "Conectar", "Accedi"],
        "open": ["Ouvrir", "Open", "Abrir", "Apri"],
        "nowc": ["wCLAUDE introuvable", "wCLAUDE not found", "wCLAUDE no encontrado", "wCLAUDE non trovato"],
        "unreadable": ["illisible", "unreadable", "ilegible", "illeggibile"],
        "toconnect": ["à connecter", "to connect", "por conectar", "da collegare"],
        "days": ["~%d j", "~%d d", "~%d d", "~%d g"],
        "al.usage": ["%@ : %d %% consommés", "%@: %d %% used", "%@: %d %% consumido", "%@: %d %% consumato"],
        "al.pace": ["%@ : hors rythme", "%@: off track", "%@: fuera de ritmo", "%@: fuori ritmo"],
        "al.way": ["%@ : très hors rythme", "%@: way off track", "%@: muy fuera de ritmo", "%@: molto fuori ritmo"],
        "al.low": ["%@ : solde bas", "%@: low balance", "%@: saldo bajo", "%@: saldo basso"],
    ]
    /// Nom affiché d'une plateforme ; le nom enregistré (réglages, historique) ne change pas.
    static func name(_ platform: String) -> String {
        platform == "Google IA" && (lang == "en" || lang == "it") ? "Google AI" : platform
    }
    static func t(_ key: String, _ args: CVarArg...) -> String {
        let index = ["fr", "en", "es", "it"].firstIndex(of: lang) ?? 1
        let format = table[key]?[index] ?? key
        return args.isEmpty ? format : String(format: format, arguments: args)
    }
}

/// La fenêtre de quota la plus en difficulté, et la phrase qui la décrit.
func summary(_ reports: [ProviderReport], loaded: Bool) -> (text: String, level: Level, meter: Meter?) {
    func ratio(_ m: Meter) -> Double { (m.used ?? 0) / max(m.target ?? 100, 1) }
    var rows: [(String, Meter)] = []
    for r in reports where r.id != "credits" {
        for m in r.meters where m.level == .warn || m.level == .over { rows.append((r.name, m)) }
    }
    if let (name, m) = rows.max(by: { ratio($0.1) < ratio($1.1) }), let used = m.used {
        let title = "\(name) \(m.label)"
        if let t = m.target, t > 0, used > t {
            let times = String(format: "%.1f", locale: Locale(identifier: L.lang), used / t)
            return (L.t("hot", title, Int(used.rounded()), times), m.level, m)
        }
        return (L.t("full", title, Int(used.rounded())), m.level, m)
    }
    if !loaded { return (L.t("loading"), .ok, nil) }
    if reports.contains(where: { $0.id != "credits" && $0.note != nil }) { return (L.t("unread"), .warn, nil) }
    return (L.t("ok"), .ok, nil)
}
