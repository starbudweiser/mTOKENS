import AppKit
import ServiceManagement
import SwiftUI

@MainActor
final class Store: ObservableObject {
    @Published var config = Config.load() { didSet { config.save(); apply(); onChange() } }
    var onChange: () -> Void = {}
    var onRefresh: () -> Void = {}

    func apply() {
        Look.readable = config.readableFont
        Look.text = config.textSize
        Socle.apply(config.theme == "light" ? .light : config.theme == "system" ? .system : .dark)
    }
}

enum Page: String, CaseIterable { case general = "p.general", look = "p.look", credits = "credits", hours = "p.hours", alerts = "p.alerts" }

private enum Sheet: Identifiable { case key, antigravity; var id: Self { self } }

/// Fenêtre de réglages (maquette validée) : 760 × 560, bandeau de 52, barre latérale de 180.
struct SettingsView: View {
    static let base = CGSize(width: 760, height: 560)
    @ObservedObject var store: Store
    @ObservedObject var model: Model
    @State var page: Page = .credits
    var connect: (String) -> Void = { _ in }
    @Environment(\.colorScheme) private var scheme
    @State private var sheet: Sheet?
    @State private var key = ""
    @State private var used = ""
    @State private var reset = Date().addingTimeInterval(7 * 86_400)
    private var p: Palette { Palette(dark: scheme == .dark) }
    private var accent: Color { Color(hex: 0x0369a1) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                (Text("m").foregroundColor(p.brand) + Text("TOKENS")).font(F(14, .bold)).padding(.leading, 90)
                Spacer()
            }
            .frame(height: 52).background(p.surface)
            .overlay(alignment: .bottom) { p.border.frame(height: 1) }
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    ForEach(Page.allCases, id: \.self) { item in
                        Button { page = item } label: {
                            Text(L.t(item.rawValue)).foregroundStyle(page == item ? p.text : p.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 6).padding(.horizontal, 10)
                                .background(page == item ? p.control : .clear, in: RoundedRectangle(cornerRadius: 4))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                    Spacer()
                }
                .padding(.vertical, 10).padding(.horizontal, 8)
                .frame(width: 180).background(p.surface)
                .overlay(alignment: .trailing) { p.border.frame(width: 1) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(L.t(page.rawValue)).font(F(18, .bold))
                            Spacer()
                            if page == .credits { button(L.t("refresh"), primary: true) { store.onRefresh() } }
                        }
                        content
                    }
                    .padding(.vertical, 16).padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .font(F(13))
        .foregroundStyle(p.text)
        .tint(accent)
        .frame(width: Self.base.width, height: Self.base.height)
        .background(p.bg)
        .sheet(item: $sheet) { which in sheetView(which) }
    }

    private func button(_ title: String, primary: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(F(12, .semibold)).foregroundStyle(primary ? .white : p.text)
                .padding(.vertical, 5).padding(.horizontal, 12)
                .background(primary ? accent : p.control, in: RoundedRectangle(cornerRadius: 4))
        }.buttonStyle(.plain)
    }

    private func toggle(_ title: String, _ value: Binding<Bool>) -> some View {
        Toggle(isOn: value) { Text(title).fixedSize(horizontal: false, vertical: true) }.toggleStyle(.checkbox)
    }

    private func choice<V: Hashable>(_ title: String, _ value: Binding<V>, _ options: [(V, String)]) -> some View {
        HStack {
            Text(title).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Picker("", selection: value) { ForEach(options, id: \.0) { Text($0.1).tag($0.0) } }.labelsHidden().fixedSize()
        }
    }

    private func group<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10, content: content)
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(p.surface).overlay(Rectangle().strokeBorder(p.border, lineWidth: 1))
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .general:
            group {
                toggle(L.t("login.item"), Binding(get: { SMAppService.mainApp.status == .enabled }, set: { on in
                    if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
                    store.objectWillChange.send()
                }))
                choice(L.t("every"), $store.config.refreshMinutes, [5.0, 10, 15, 30, 60].map { ($0, L.t("minutes", Int($0))) })
                toggle(L.t("card"), $store.config.showCard)
                toggle(L.t("floating"), $store.config.cardFloating)
            }
            group {
                toggle(L.t("autoinstall"), $store.config.autoInstall)
                HStack {
                    button(L.t("check")) { UpdateEngine.shared.checkNow() }
                    button(L.t("about.menu")) { About.show() }
                }
            }
        case .look:
            group {
                choice(L.t("theme"), $store.config.theme, [("dark", L.t("dark")), ("light", L.t("light")), ("system", L.t("auto"))])
                toggle(L.t("readable"), $store.config.readableFont)
                choice(L.t("textsize"), $store.config.textSize, [1.0, 1.15, 1.3, 1.5].map { ($0, "\(Int(($0 * 100).rounded())) %") })
                choice(L.t("uisize"), $store.config.zoom, [0.9, 1.0, 1.15, 1.3, 1.5].map { ($0, "\(Int(($0 * 100).rounded())) %") })
            }
        case .hours:
            group {
                toggle(L.t("wh.on"), $store.config.workHoursEnabled)
                HStack(spacing: 6) {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        let on = store.config.workDays.contains(day)
                        button(Self.dayName(day), primary: on) {
                            if on { store.config.workDays.removeAll { $0 == day } } else { store.config.workDays.append(day) }
                        }
                    }
                }
                choice(L.t("wh.from"), $store.config.workStart, (0..<24).map { (Double($0), "\($0):00") })
                choice(L.t("wh.to"), $store.config.workEnd, (1...24).map { (Double($0), "\($0):00") })
            }
        case .alerts:
            group {
                toggle(L.t("al.on"), $store.config.alertsEnabled)
                choice(L.t("al.threshold"), $store.config.alertPercent, [50.0, 70, 80, 90].map { ($0, "\(Int($0)) %") })
                choice(L.t("al.days"), $store.config.lowDays, [1.0, 3, 7, 14].map { ($0, L.t("ndays", Int($0))) })
            }
        case .credits:
            credits
        }
    }

    private static func dayName(_ weekday: Int) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: L.lang)
        return f.shortWeekdaySymbols[weekday - 1]
    }

    private func value(_ name: String) -> String {
        model.reports.first { $0.id == "credits" }?.meters.first { $0.label == name }?.value ?? "—"
    }

    private var credits: some View {
        let ag = model.reports.first { $0.id == "antigravity" }?.meters.first?.value ?? "—"
        var rows: [(String, String, String, String, () -> Void)] = [
            ("ElevenLabs", L.t("src.api"), value("ElevenLabs"), L.t("editkey"), { key = ""; sheet = .key })
        ]
        for platform in store.config.platforms {
            let source = platform.value != nil && platform.selector.isEmpty ? L.t("src.manual") : L.t("src.web")
            rows.append((platform.name, source, value(platform.name), L.t("connect"), { connect(platform.name) }))
        }
        rows.append(("Antigravity", L.t("src.manual"), ag, L.t("enter"), { sheet = .antigravity }))
        return VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                tableRow(L.t("platform").uppercased(), L.t("source").uppercased(), L.t("balance").uppercased(), header: true) { EmptyView() }
                ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                    tableRow(r.0, r.1, r.2) { button(r.3, r.4) }
                }
            }
            .background(p.surface).overlay(Rectangle().strokeBorder(p.border, lineWidth: 1))
            Text(L.t("web.hint")).foregroundStyle(p.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func tableRow<A: View>(_ a: String, _ b: String, _ c: String, header: Bool = false, @ViewBuilder action: () -> A) -> some View {
        HStack(spacing: 0) {
            Text(a).frame(width: 130, alignment: .leading)
            Text(b).foregroundStyle(p.muted).frame(width: 100, alignment: .leading)
            Text(c).frame(width: 80, alignment: .leading)
            Spacer()
            action().fixedSize()
        }
        .font(header ? F(11, .bold) : F(13))
        .foregroundStyle(header ? p.muted : p.text)
        .lineLimit(1)
        .padding(.vertical, 8).padding(.horizontal, 10)
        .overlay(alignment: .bottom) { p.border.frame(height: 1) }
    }

    @ViewBuilder private func sheetView(_ which: Sheet) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if which == .key {
                Text(L.t("key")).font(F(15, .bold))
                SecureField("", text: $key).frame(width: 320)
            } else {
                Text("Antigravity").font(F(15, .bold))
                HStack { Text(L.t("ag.used")); TextField("", text: $used).frame(width: 70) }
                DatePicker(L.t("ag.reset"), selection: $reset)
            }
            HStack {
                Spacer()
                button(L.t("cancel")) { sheet = nil }
                button(L.t("save"), primary: true) {
                    if which == .key {
                        if !key.isEmpty { Self.storeKey(key) }
                    } else if let v = parseNumber(used) {
                        store.config.antigravityUsed = min(100, v)
                        store.config.antigravityReset = reset.timeIntervalSince1970
                    }
                    sheet = nil
                    store.onRefresh()
                }
            }
        }
        .padding(20).foregroundStyle(p.text).background(p.surface)
    }

    /// Clé rangée dans le Trousseau par /usr/bin/security (qui la relit ensuite sans invite), transmise par l'entrée standard.
    private static func storeKey(_ key: String) {
        guard key.range(of: #"^[A-Za-z0-9_\-]+$"#, options: .regularExpression) != nil else { return }
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["-i"]
        process.standardInput = pipe
        guard (try? process.run()) != nil else { return }
        pipe.fileHandleForWriting.write(Data("add-generic-password -U -s com.starbudweiser.mTOKENS -a elevenlabs -w \(key)\n".utf8))
        try? pipe.fileHandleForWriting.close()
        process.waitUntilExit()
    }
}

/// Fenêtre dessinée à la densité de la taille choisie, pour un texte net une fois agrandi.
final class ZoomWindow: NSWindow {
    var factor: CGFloat = 1
    override var backingScaleFactor: CGFloat { super.backingScaleFactor * factor }
}
