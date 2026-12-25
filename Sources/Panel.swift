import SwiftUI

extension Color {
    init(hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

/// Couleurs de la maquette validée (Socle standard, sombre et sable).
struct Palette {
    let dark: Bool
    private func c(_ d: UInt32, _ l: UInt32) -> Color { Color(hex: dark ? d : l) }
    var surface: Color { c(0x1c1c1f, 0xf7f1e3) }
    var bg: Color { c(0x131316, 0xece3d0) }
    var control: Color { c(0x2c2c31, 0xe1d6bd) }
    var border: Color { c(0x303035, 0xd6c9ab) }
    var text: Color { c(0xf5f5f7, 0x2b2619) }
    var muted: Color { c(0x98989f, 0x5c533d) }
    var brand: Color { c(0x2dd4bf, 0x0f766e) }
    var track: Color { dark ? Color.white.opacity(0.09) : Color(hex: 0xdbcdae) }
    func bar(_ l: Level) -> Color { l == .ok ? c(0x30d158, 0x276038) : l == .warn ? c(0xff9f0a, 0xa86a0a) : l == .over ? c(0xff453a, 0x9e2c1b) : .clear }
    func pill(_ l: Level) -> (Color, Color) {
        l == .over ? (c(0x4a1c1c, 0xf0cfc2), c(0xfecaca, 0x9e2c1b))
            : l == .warn ? (c(0x3f2a0c, 0xf1ddb0), c(0xfde68a, 0x764b06)) : (c(0x14391f, 0xe3e8c9), c(0x86efac, 0x276038))
    }
}

/// Police et taille du texte choisies dans les réglages.
enum Look {
    nonisolated(unsafe) static var readable = false
    nonisolated(unsafe) static var text: CGFloat = 1
}

func F(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    Look.readable ? .custom("Atkinson Hyperlegible Next", fixedSize: size * Look.text).weight(weight)
        : .system(size: size * Look.text, weight: weight)
}

/// Agrandit tout le contenu, mise en page comprise (taille de l'interface).
struct Zoom: ViewModifier {
    let factor: CGFloat
    private struct Box: Layout {
        let factor: CGFloat
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let s = subviews[0].sizeThatFits(.unspecified)
            return CGSize(width: s.width * factor, height: s.height * factor)
        }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: .unspecified)
        }
    }
    func body(content: Content) -> some View { Box(factor: factor) { content.scaleEffect(factor, anchor: .topLeading) } }
}

final class Model: ObservableObject {
    @Published var reports: [ProviderReport] = []
    @Published var updatedAt: Date?
}

struct PanelView: View {
    @ObservedObject var model: Model
    @Environment(\.colorScheme) private var scheme
    var refresh: () -> Void = {}
    var settings: () -> Void = {}
    var quit: () -> Void = {}
    private var p: Palette { Palette(dark: scheme == .dark) }
    private var shape: UnevenRoundedRectangle { UnevenRoundedRectangle(bottomLeadingRadius: 6, bottomTrailingRadius: 6) }

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, 2).padding(.bottom, 10)
            banner.padding(.bottom, 10)
            ForEach(model.reports, id: \.id) { card($0).padding(.bottom, 6) }
            HStack {
                if let at = model.updatedAt { Text(L.t("updated", max(0, Int(Date().timeIntervalSince(at) / 60)))) }
                Spacer()
                Button(action: quit) { Text(L.t("quit")).fontWeight(.medium).foregroundStyle(p.text) }.buttonStyle(.plain)
            }
            .font(F(11.5)).foregroundStyle(p.muted).padding(.horizontal, 2).padding(.top, 2)
        }
        .padding(12)
        .frame(width: 344 * Look.text)
        .foregroundStyle(p.text)
        .background(p.surface)
        .clipShape(shape)
        .overlay(shape.strokeBorder(p.border, lineWidth: 1))
        .fixedSize()
    }

    private var header: some View {
        HStack(spacing: 8) {
            (Text("m").foregroundColor(p.brand) + Text("TOKENS")).font(F(14, .bold))
            Spacer()
            if let at = model.updatedAt { Text(at, format: .dateTime.hour().minute()).font(F(12).monospacedDigit()).foregroundStyle(p.muted) }
            icon("arrow.clockwise", refresh)
            icon("gearshape.fill", settings)
        }
    }

    private func icon(_ glyph: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: glyph).font(.system(size: 17 * Look.text, weight: .medium)).frame(width: 30 * Look.text, height: 30 * Look.text).background(p.control, in: RoundedRectangle(cornerRadius: 4))
        }.buttonStyle(.plain)
    }

    private var banner: some View {
        let (text, level, _) = summary(model.reports, loaded: model.updatedAt != nil)
        let colors = p.pill(level)
        return HStack(spacing: 8) {
            Text(level == .ok ? "✓" : "▲")
            Text(text)
            Spacer(minLength: 0)
        }
        .font(F(12.5, .medium)).foregroundStyle(colors.1)
        .padding(.vertical, 8).padding(.horizontal, 10)
        .background(colors.0, in: RoundedRectangle(cornerRadius: 4))
    }

    private func card(_ r: ProviderReport) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(r.letter).font(F(11, .bold)).foregroundStyle(.white)
                    .frame(width: 22 * Look.text, height: 22 * Look.text).background(Color(hex: r.color), in: RoundedRectangle(cornerRadius: 6))
                Text(r.name).font(F(13, .semibold))
                Spacer()
                if !r.plan.isEmpty {
                    Text(r.plan).font(F(10.5, .semibold)).kerning(0.4).foregroundStyle(p.muted)
                        .padding(.vertical, 2).padding(.horizontal, 8).background(p.control, in: RoundedRectangle(cornerRadius: 4))
                }
            }.padding(.bottom, 6)
            if let note = r.note {
                Text(note).font(F(12)).foregroundStyle(p.muted).padding(.vertical, 4).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(r.meters.enumerated()), id: \.offset) { row($0.element) }
        }
        .padding(.top, 10).padding(.horizontal, 10).padding(.bottom, 8)
        .background(p.bg, in: RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(p.border, lineWidth: 1))
    }

    private func row(_ m: Meter) -> some View {
        HStack(spacing: 10) {
            Text(L.name(m.label)).foregroundStyle(p.muted).lineLimit(1).frame(width: 68 * Look.text, alignment: .leading)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(p.track)
                    RoundedRectangle(cornerRadius: 2).fill(p.bar(m.level)).frame(width: g.size.width * min(100, m.bar ?? 0) / 100)
                    if let t = m.target {
                        Rectangle().fill(p.text.opacity(0.85)).frame(width: 2, height: 14).offset(x: g.size.width * t / 100 - 1)
                    }
                }.frame(height: 8)
            }.frame(height: 8)
            Text(m.value).fontWeight(.semibold).lineLimit(1).fixedSize().frame(minWidth: 36 * Look.text, alignment: .trailing)
            Text(m.detail).font(F(11.5)).foregroundStyle(p.muted).lineLimit(1).minimumScaleFactor(0.85).frame(width: 62 * Look.text, alignment: .trailing)
        }
        .font(F(12).monospacedDigit())
        .padding(.vertical, 4)
    }
}

/// Carte de bureau (maquette validée) : anneau de la pire fenêtre, phrase, une ligne par compteur lu.
struct CardView: View {
    @ObservedObject var model: Model
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(dark: scheme == .dark) }

    var body: some View {
        let state = summary(model.reports, loaded: model.updatedAt != nil)
        var rows: [(String, Meter)] = []
        for r in model.reports {
            for m in r.meters where m.bar != nil { rows.append((r.id == "credits" ? L.name(m.label) : "\(r.name) \(m.label)", m)) }
        }
        let worst = state.meter ?? rows.map(\.1).filter { $0.used != nil }.max { $0.used! < $1.used! }
        let used = worst?.used ?? 0
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().stroke(p.track, lineWidth: 7)
                    Circle().trim(from: 0, to: min(1, used / 100)).stroke(p.bar(worst?.level ?? .ok), lineWidth: 7).rotationEffect(.degrees(-90))
                    Text(worst == nil ? "—" : "\(Int(used.rounded())) %").font(F(13, .bold))
                }.frame(width: 49, height: 49).padding(3.5)
                VStack(alignment: .leading, spacing: 2) {
                    (Text("m").foregroundColor(p.brand) + Text("TOKENS")).font(F(13, .bold))
                    Text(state.text).font(F(13)).foregroundStyle(p.muted).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }.padding(.bottom, 12)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 10) {
                    Text(row.0).foregroundStyle(p.muted).lineLimit(1).minimumScaleFactor(0.85).frame(width: 90 * Look.text, alignment: .leading)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 2).fill(p.track)
                            RoundedRectangle(cornerRadius: 2).fill(p.bar(row.1.level)).frame(width: g.size.width * min(100, row.1.bar ?? 0) / 100)
                        }
                    }.frame(height: 8)
                    Text(row.1.value).fontWeight(.bold).fixedSize().frame(minWidth: 36 * Look.text, alignment: .trailing)
                }.font(F(12).monospacedDigit()).padding(.vertical, 4)
            }
        }
        .padding(14)
        .frame(width: 300 * Look.text)
        .foregroundStyle(p.text)
        .background(p.surface, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(p.border, lineWidth: 1))
        .fixedSize()
    }
}
