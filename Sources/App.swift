import AppKit
import CoreText
import SwiftUI
import UserNotifications

@main
enum Main {
    @MainActor static func main() {
        let args = CommandLine.arguments
        if args.contains("--dump") || args.contains("--snapshot") {
            Task { @MainActor in await headless(args); exit(0) }
            RunLoop.main.run()
        }
        registerFont()
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    static func registerFont() {
        if let url = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// Essais sans fenêtre : --dump affiche les compteurs, --snapshot <dossier> [light] rend panneau, carte et réglages.
    @MainActor static func headless(_ args: [String]) async {
        _ = NSApplication.shared
        registerFont()
        let store = Store()
        Look.readable = args.contains("readable")
        Look.text = args.contains("big") ? 1.5 : 1
        if args.contains("read") { await AppDelegate.readBalances(store) }
        let model = Model()
        model.reports = args.contains("demo") ? demoReports(store.config) : await AppDelegate.fetch(store.config)
        model.updatedAt = Date()
        for r in model.reports {
            print(r.name, r.plan, r.note ?? "")
            for m in r.meters { print("  ", m.label, m.value, m.detail, m.level, m.target.map { "cible \(Int($0))" } ?? "") }
        }
        guard let i = args.firstIndex(of: "--snapshot"), args.count > i + 1 else { return }
        let scheme: ColorScheme = args.contains("light") ? .light : .dark
        let views: [(String, AnyView)] = [("panel", AnyView(PanelView(model: model))), ("card", AnyView(CardView(model: model)))]
            + Page.allCases.map { page in ("set-\(page)", AnyView(SettingsView(store: store, model: model, page: page))) }
        _ = NSApplication.shared
        for (name, view) in views {
            // Fenêtre hors écran, jamais affichée : les contrôles AppKit et les listes défilantes sont rendus.
            let host = NSHostingView(rootView: view.environment(\.colorScheme, scheme))
            host.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            host.frame = NSRect(origin: .zero, size: host.fittingSize)
            let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            try? await Task.sleep(for: .seconds(0.3))
            if let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width) * 2, pixelsHigh: Int(host.bounds.height) * 2,
                                          bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                          colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) {
                rep.size = host.bounds.size
                host.cacheDisplay(in: host.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(args[i + 1])/\(name).png"))
            }
        }
    }
}

/// Valeurs d'exemple pour les captures publiées : jamais les soldes réels.
func demoReports(_ config: Config) -> [ProviderReport] {
    func window(_ label: String, _ initial: String, _ used: Double, _ hours: Double, _ span: Double) -> Meter {
        Pace.window(label: label, initial: initial, used: used, resetsAt: Date().addingTimeInterval(hours * 3600), span: span * 3600, config: config)
    }
    func credit(_ name: String, _ bar: Double?, _ value: String, _ level: Level = .ok) -> Meter {
        Meter(label: name, bar: bar, value: value, detail: Pace.resetText(Date()), level: level)
    }
    return [
        ProviderReport(id: "claude", name: "Claude", letter: "C", color: 0xd97757, plan: "MAX",
                       meters: [window("5 h", "s", 18, 3.6, 5), window(L.t("week"), "w", 62, 87, 168)]),
        ProviderReport(id: "credits", name: L.t("credits"), letter: "$", color: 0x6467f2, plan: L.t("balances"),
                       meters: [credit("ElevenLabs", 58, "58 %"), credit("Google IA", nil, "1200"), credit("HeyGen", 80, "32/40"),
                                credit("Higgsfield", 20, "2/10", .warn), credit("Un.tablo", nil, "3150"), credit("Jev", nil, "12 $")]),
    ]
}

private final class Panel: NSPanel { override var canBecomeKey: Bool { true } }

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var statusItem: NSStatusItem!
    private let model = Model()
    private var panel: NSPanel?
    private var monitor: Any?
    private var timer: Timer?
    private var busy = false
    private let store = Store()
    private var settingsWindow: ZoomWindow?
    private var signIn: SignInWindow?
    private var cardWindow: NSPanel?
    private var interval = 0.0
    private var webReadAt = Date.distantPast
    private var keys: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "mTOKENS"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggle)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        store.apply()
        store.onChange = { [weak self] in DispatchQueue.main.async { self?.applySettings() } }
        store.onRefresh = { [weak self] in self?.webReadAt = .distantPast; self?.refresh() }
        if !(Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev") {
            UpdateEngine.shared.configure(repo: "mTOKENS", lang: { L.lang }, brandName: "mTOKENS")
            UpdateEngine.shared.autoInstall = { Config.load().autoInstall }
            UpdateEngine.shared.start()
        }
        // ⌥ + / ⌥ − / ⌥ 0 : taille de toute l'interface.
        keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            guard let self, e.modifierFlags.contains(.option) else { return e }
            let levels = [0.9, 1.0, 1.15, 1.3, 1.5], i = levels.firstIndex(of: self.store.config.zoom) ?? 1
            switch e.charactersIgnoringModifiers {
            case "+", "=": self.store.config.zoom = levels[min(i + 1, levels.count - 1)]
            case "-": self.store.config.zoom = levels[max(i - 1, 0)]
            case "0", "à": self.store.config.zoom = 1
            default: return e
            }
            return nil
        }
        applySettings()
        refresh()
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }

    nonisolated static func fetch(_ config: Config) async -> [ProviderReport] {
        async let claude = Claude.report(config)
        async let antigravity = Antigravity.report(config)
        async let credits = Credits.report(config)
        return await [claude, antigravity, credits].compactMap { $0 }
    }

    func refresh() {
        guard !busy else { return }
        busy = true
        Task {
            if Date().timeIntervalSince(webReadAt) > 3600 {
                webReadAt = Date()
                await Self.readBalances(store)
            }
            let config = store.config
            let reports = await Self.fetch(config)
            model.reports = reports
            model.updatedAt = Date()
            busy = false
            drawStatus()
            if config.alertsEnabled { alert(reports, config) }
            if cardWindow != nil { showCard() }
        }
    }

    // MARK: - Barre de menus : les trois fenêtres les plus chargées, en anneaux colorés

    private func drawStatus() {
        guard let button = statusItem.button else { return }
        // Carte de bureau affichée : l'icône se réduit à un anneau, les chiffres sont sur la carte.
        if store.config.showCard {
            let ring = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
                let path = NSBezierPath(); path.lineWidth = 2.6
                path.appendArc(withCenter: NSPoint(x: 9, y: 9), radius: 6.5, startAngle: 90, endAngle: -160, clockwise: true)
                NSColor.black.setStroke(); path.stroke()
                NSBezierPath(ovalIn: NSRect(x: 6.7, y: 6.7, width: 4.6, height: 4.6)).fill()
                return true
            }
            ring.isTemplate = true
            button.title = ""
            button.image = ring
            return
        }
        let top = Array(model.reports.filter { $0.id != "credits" }
            .flatMap { r in r.meters.map { (r, $0) } }
            .sorted { ($0.1.used ?? 0) > ($1.1.used ?? 0) }.prefix(3))
        guard !top.isEmpty else { button.image = nil; button.title = "mTOKENS"; return }
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        let widths = top.map { 42 + ($0.1.value as NSString).size(withAttributes: [.font: font]).width }
        let size = NSSize(width: widths.reduce(0, +) + CGFloat(top.count - 1) * 12, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            var x: CGFloat = 0
            for ((report, meter), width) in zip(top, widths) {
                let tile = NSRect(x: x, y: 2, width: 14, height: 14)
                NSColor(Color(hex: report.color)).setFill()
                NSBezierPath(roundedRect: tile, xRadius: 4, yRadius: 4).fill()
                Self.center(report.letter, in: tile, font: .systemFont(ofSize: 8, weight: .bold), color: .white)
                let c = NSPoint(x: x + 28, y: 9)
                let ring = NSBezierPath(); ring.lineWidth = 3
                ring.appendArc(withCenter: c, radius: 7.5, startAngle: 0, endAngle: 360)
                NSColor.labelColor.withAlphaComponent(0.18).setStroke(); ring.stroke()
                let arc = NSBezierPath(); arc.lineWidth = 3
                arc.appendArc(withCenter: c, radius: 7.5, startAngle: 90, endAngle: 90 - 3.6 * min(100, meter.used ?? 0), clockwise: true)
                (meter.level == .over ? NSColor.systemRed : meter.level == .warn ? .systemOrange : .systemGreen).setStroke(); arc.stroke()
                Self.center(meter.initial, in: NSRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12), font: .systemFont(ofSize: 7.5, weight: .bold), color: .labelColor)
                (meter.value as NSString).draw(at: NSPoint(x: x + 42, y: 1.5), withAttributes: [.font: font, .foregroundColor: NSColor.labelColor])
                x += width + 12
            }
            return true
        }
        button.title = ""
        button.image = image
    }

    private nonisolated static func center(_ text: String, in r: NSRect, font: NSFont, color: NSColor) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let s = (text as NSString).size(withAttributes: attrs)
        (text as NSString).draw(at: NSPoint(x: r.midX - s.width / 2, y: r.midY - s.height / 2), withAttributes: attrs)
    }

    // MARK: - Réglages, carte de bureau, pages web

    private func applySettings() {
        let wanted = max(1, store.config.refreshMinutes) * 60
        if wanted != interval {
            interval = wanted
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: wanted, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
        }
        model.objectWillChange.send()
        if settingsWindow != nil { sizeSettings() }
        drawStatus()
        if store.config.showCard { showCard() } else { cardWindow?.orderOut(nil); cardWindow = nil }
    }

    /// Soldes lus dans wCLAUDE, au plus une fois par heure (ou sur demande).
    static func readBalances(_ store: Store) async {
        let (source, close) = await pageSource()
        defer { close() }
        for platform in store.config.platforms {
            guard let recipe = recipes[platform.name] else { continue }
            let reading = await read(recipe, via: source)
            guard let i = store.config.platforms.firstIndex(where: { $0.name == platform.name }) else { continue }
            var p = store.config.platforms[i]
            switch reading {
            case .balance(let value, let total):
                p.value = value; p.total = total; p.signIn = false; p.updated = Date().timeIntervalSince1970
            case .signIn: p.signIn = true
            case .unreadable: continue
            }
            store.config.platforms[i] = p
        }
    }

    @objc private func openSettings() {
        close()
        if settingsWindow == nil {
            let w = ZoomWindow(contentRect: NSRect(origin: .zero, size: SettingsView.base),
                               styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.title = L.t("set.title")
            w.isReleasedWhenClosed = false
            settingsWindow = w
            sizeSettings()
            w.center()
        }
        settingsWindow?.present()
        placeButtons()
    }

    private func sizeSettings() {
        guard let w = settingsWindow else { return }
        let z = store.config.zoom
        w.factor = z
        let page = (w.contentView as? NSHostingView<SettingsRoot>)?.rootView
        if page == nil {
            w.contentView = NSHostingView(rootView: SettingsRoot(store: store, model: model, connect: { [weak self] in self?.connect($0) }))
        }
        w.setContentSize(NSSize(width: SettingsView.base.width * z, height: SettingsView.base.height * z))
        placeButtons()
    }

    /// Boutons de fenêtre centrés dans le bandeau de 52 points.
    private func placeButtons() {
        guard let w = settingsWindow else { return }
        for (i, kind) in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].enumerated() {
            guard let b = w.standardWindowButton(kind), let bar = b.superview else { continue }
            let y = w.frame.height - 26 * store.config.zoom - b.frame.height / 2
            b.setFrameOrigin(bar.convert(NSPoint(x: 16 + CGFloat(i) * 20, y: y), from: nil))
        }
    }

    private func connect(_ name: String) {
        let url = name == "Claude" ? ClaudeWeb.url : recipes[name]?.url
        guard let url else { return }
        Task {
            if let browser = WClaude(), await browser.start() {
                await browser.show(url)
                browser.close()
                NSWorkspace.shared.runningApplications.first { $0.localizedName == "wCLAUDE" }?.activate()
            } else {
                // Sans wCLAUDE : fenêtre de connexion de mTOKENS, puis relecture tout de suite.
                signIn = SignInWindow(name: name, url: url, onClose: { [weak self] in self?.store.onRefresh() })
                signIn?.show()
            }
        }
    }

    /// Un glisser sur n'importe quel point de la carte la déplace (un NSHostingView ne le permet pas seul).
    private final class DragHost<Content: View>: NSHostingView<Content> {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    private func showCard() {
        let root = CardView(model: model).modifier(Zoom(factor: store.config.zoom))
        let new = cardWindow == nil
        let w = cardWindow ?? NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        if new {
            w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false
            w.isMovableByWindowBackground = true
            w.collectionBehavior = [.canJoinAllSpaces, .stationary]
            cardWindow = w
            let host = DragHost(rootView: root)
            let menu = NSMenu()
            menu.addItem(withTitle: L.t("refresh"), action: #selector(menuRefresh), keyEquivalent: "").target = self
            menu.addItem(withTitle: L.t("set.title"), action: #selector(openSettings), keyEquivalent: "").target = self
            menu.addItem(withTitle: L.t("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
            host.menu = menu
            w.contentView = host
        }
        // Le contenu est mis à jour sur place : remplacer la vue pendant un glisser l'interromprait.
        (w.contentView as? DragHost<ModifiedContent<CardView, Zoom>>)?.rootView = root
        let size = w.contentView?.fittingSize ?? .zero
        w.level = store.config.cardFloating ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        if new {
            let area = NSScreen.main?.visibleFrame ?? .zero
            var top = UserDefaults.standard.string(forKey: "card.topLeft").map(NSPointFromString) ?? NSPoint(x: area.maxX - size.width - 24, y: area.maxY - 24)
            // Écran débranché depuis : la carte revient sur l'écran principal.
            if !NSScreen.screens.contains(where: { $0.frame.contains(top) }) { top = NSPoint(x: area.maxX - size.width - 24, y: area.maxY - 24) }
            w.setContentSize(size)
            w.setFrameTopLeftPoint(top)
            NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: w, queue: .main) { _ in
                MainActor.assumeIsolated {
                    UserDefaults.standard.set(NSStringFromPoint(NSPoint(x: w.frame.minX, y: w.frame.maxY)), forKey: "card.topLeft")
                }
            }
        } else if abs(w.frame.width - size.width) > 0.5 || abs(w.frame.height - size.height) > 0.5 {
            let top = NSPoint(x: w.frame.minX, y: w.frame.maxY)
            w.setContentSize(size)
            w.setFrameTopLeftPoint(top)
        }
        w.orderFront(nil)
    }

    @objc private func menuRefresh() { store.onRefresh() }
    @objc private func openAbout() { About.show() }
    @objc private func checkUpdates() { UpdateEngine.shared.checkNow() }

    /// Clic droit sur l'icône.
    private func showMenu() {
        let menu = NSMenu()
        for (title, action) in [("about.menu", #selector(openAbout)), ("set.title", #selector(openSettings)), ("check", #selector(checkUpdates))] {
            menu.addItem(withTitle: L.t(title), action: action, keyEquivalent: "").target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: L.t("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        statusItem.socleShow(menu)
    }

    // MARK: - Panneau sous l'icône

    @objc private func toggle() {
        if NSApp.currentEvent?.type == .rightMouseUp { close(); showMenu(); return }
        if panel != nil { close(); return }
        guard let button = statusItem.button, let anchor = button.window?.frame else { return }
        let host = NSHostingView(rootView: PanelView(model: model, refresh: { [weak self] in self?.store.onRefresh() },
                                                     settings: { [weak self] in self?.openSettings() },
                                                     quit: { NSApp.terminate(nil) }).modifier(Zoom(factor: store.config.zoom)))
        let size = host.fittingSize
        let p = Panel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.contentView = host
        // Écran de l'icône ; si la fenêtre connue est loin du pointeur (macOS 27, second écran), sous le pointeur.
        let mouse = NSEvent.mouseLocation
        let inIcon = anchor.insetBy(dx: -4, dy: -4).contains(mouse)
        let screen = NSScreen.screens.first { $0.frame.contains(inIcon ? NSPoint(x: anchor.midX, y: anchor.midY - 1) : mouse) } ?? NSScreen.main!
        let area = screen.visibleFrame
        let x = min(max((inIcon ? anchor.midX : mouse.x) - size.width / 2, area.minX + 4), area.maxX - size.width - 4)
        p.setFrameOrigin(NSPoint(x: x, y: area.maxY - size.height))
        p.makeKeyAndOrderFront(nil)
        panel = p
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.close() }
        }
    }

    private func close() {
        panel?.orderOut(nil); panel = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    // MARK: - Alertes : une fois par fenêtre, réarmées au reset

    private func alert(_ reports: [ProviderReport], _ config: Config) {
        for r in reports {
            for m in r.meters {
                let name = r.id == "credits" ? L.name(m.label) : "\(r.name) \(m.label)"
                guard let used = m.used else {
                    let key = "alert.low.\(m.label)"
                    if m.level == .over { send(key, "low", L.t("al.low", name), m.value) }
                    else if m.level != .unknown { UserDefaults.standard.removeObject(forKey: key) }
                    continue
                }
                let cycle = m.resetsAt.map { String(Int($0.timeIntervalSince1970 / 600)) } ?? "-"
                if used >= config.alertPercent { send("alert.use.\(name)", cycle, L.t("al.usage", name, Int(used)), m.detail) }
                guard let t = m.target, t >= 10, used >= 10 else { continue }
                if used / t > 3 { send("alert.way.\(name)", cycle, L.t("al.way", name), m.detail) }
                else if used / t > 1.5 { send("alert.pace.\(name)", cycle, L.t("al.pace", name), m.detail) }
            }
        }
    }

    private func send(_ key: String, _ cycle: String, _ title: String, _ body: String) {
        guard UserDefaults.standard.string(forKey: key) != cycle else { return }
        let content = UNMutableNotificationContent()
        content.title = title; content.body = body; content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: key, content: content, trigger: nil)) { error in
            if error == nil { UserDefaults.standard.set(cycle, forKey: key) }
        }
    }
}

struct SettingsRoot: View {
    @ObservedObject var store: Store
    @ObservedObject var model: Model
    var connect: (String) -> Void
    var body: some View {
        SettingsView(store: store, model: model, connect: connect)
            .modifier(Zoom(factor: store.config.zoom))
            .ignoresSafeArea()
    }
}
