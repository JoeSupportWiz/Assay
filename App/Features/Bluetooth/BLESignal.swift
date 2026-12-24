import SwiftUI

// Signal strength on one horizontal scale, from -100 to -30 dBm. The list's legend, every row and the device page
// all use it at the same width, so a mark means the same thing wherever it stands.

enum BLEScale {
    static let floor = -100, ceiling = -30
    /// Where one word for the signal ends and the next begins.
    static let ticks = [-80, -67, -55]
    static let bands: [(name: String, low: Int, high: Int)] = [("Weak", floor, -80), ("Fair", -80, -67), ("Good", -67, -55), ("Strong", -55, ceiling)]

    static func word(_ dbm: Int) -> String { dbm >= -55 ? "Strong" : dbm >= -67 ? "Good" : dbm >= -80 ? "Fair" : "Weak" }
    static func share(_ dbm: Int) -> CGFloat { CGFloat(min(max(dbm, floor), ceiling) - floor) / CGFloat(ceiling - floor) }
    /// With a real minus sign, which is as wide as a digit.
    static func text(_ dbm: Int) -> String { dbm < 0 ? "\u{2212}\(-dbm)" : "\(dbm)" }
    static func spoken(_ dbm: Int) -> String { "Signal \(word(dbm)), \(dbm) decibel-milliwatts" }

    static func ago(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        return s < 60 ? "\(s) s ago" : s < 3600 ? "\(s / 60) min ago" : "\(s / 3600) h ago"
    }
}

extension BLEPeripheralInfo {
    /// How long ago the signal was reported, once that is no longer now: the scan has stopped, or the device has gone quiet.
    func staleFor(_ now: Date, scanning: Bool) -> TimeInterval? {
        guard !isDemo, let at = lastReadingAt else { return nil }
        let age = max(0, now.timeIntervalSince(at))
        return scanning && age < 10 ? nil : age
    }
}

extension Theme {
    /// The measured length on a ruler: the module's blue, or the theme's own.
    var signalFill: Color {
        if let palette { return palette.lightest }
        return id == .millennium ? Color(hex: 0x0F56D4) : id == .pinstripe ? Color(hex: 0x2A62CC) : Palette.skyDeep
    }
    var signalOnHero: Color { palette?.lightest ?? Palette.sky }
}

// MARK: - Drawing

enum BLERulerArt {
    struct Mark { let dbm: Int; var tall = true; var stale = false }

    /// One reading: the scale, its measured length and a mark where it stands. An old reading is dashed and hollow.
    static func bar(_ context: GraphicsContext, _ size: CGSize, dbm: Int, stale: Bool, fill: Color, ink: Color, rule: Color) {
        let mid = size.height / 2, x = min(max(BLEScale.share(dbm) * size.width, 3), size.width - 3)
        var track = Path()
        track.move(to: CGPoint(x: 0, y: mid)); track.addLine(to: CGPoint(x: size.width, y: mid))
        context.stroke(track, with: .color(rule), lineWidth: 1)
        for tick in BLEScale.ticks { line(context, x: BLEScale.share(tick) * size.width, from: mid - 4, to: mid + 4, rule) }
        var length = Path()
        length.move(to: CGPoint(x: 0, y: mid)); length.addLine(to: CGPoint(x: x, y: mid))
        context.stroke(length, with: .color(stale ? ink : fill), style: stale ? StrokeStyle(lineWidth: 1.5, dash: [3, 3]) : StrokeStyle(lineWidth: 4))
        mark(context, x: x, from: 1, to: size.height - 1, width: 5, stale: stale, ink)
    }

    /// Every reading at once. Named devices stand taller.
    static func legend(_ context: GraphicsContext, _ size: CGSize, marks: [Mark], ink: Color, quiet: Color, rule: Color) {
        for tick in BLEScale.ticks { line(context, x: BLEScale.share(tick) * size.width, from: 0, to: size.height, rule) }
        var base = Path()
        base.move(to: CGPoint(x: 0, y: size.height - 0.5)); base.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
        context.stroke(base, with: .color(rule), lineWidth: 1)
        for m in marks.sorted(by: { !$0.tall && $1.tall }) {
            let x = min(max(BLEScale.share(m.dbm) * size.width, 2.5), size.width - 2.5)
            mark(context, x: x, from: m.tall ? 5 : size.height * 0.55, to: size.height - 1, width: 4, stale: m.stale, m.tall ? ink : quiet)
        }
    }

    /// Recent readings hanging from the ruler on the same scale: strength runs across, time runs down, the newest is at the top.
    static func trace(_ context: GraphicsContext, _ size: CGSize, history: [Int], ink: Color, rule: Color) {
        for tick in BLEScale.ticks {
            var p = Path()
            p.move(to: CGPoint(x: BLEScale.share(tick) * size.width, y: 0)); p.addLine(to: CGPoint(x: BLEScale.share(tick) * size.width, y: size.height))
            context.stroke(p, with: .color(rule), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
        }
        guard history.count >= 2 else { return }
        let step = (size.height - 3) / CGFloat(max(1, history.count - 1))
        var path = Path()
        for (i, dbm) in history.reversed().enumerated() {
            let point = CGPoint(x: BLEScale.share(dbm) * size.width, y: 1.5 + CGFloat(i) * step)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
    }

    private static func line(_ context: GraphicsContext, x: CGFloat, from top: CGFloat, to bottom: CGFloat, _ colour: Color) {
        var p = Path()
        p.move(to: CGPoint(x: x, y: top)); p.addLine(to: CGPoint(x: x, y: bottom))
        context.stroke(p, with: .color(colour), lineWidth: 1)
    }

    private static func mark(_ context: GraphicsContext, x: CGFloat, from top: CGFloat, to bottom: CGFloat, width: CGFloat, stale: Bool, _ ink: Color) {
        if stale {
            let p = Path(roundedRect: CGRect(x: x - width / 2, y: top, width: width, height: bottom - top), cornerRadius: width / 2)
            context.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: 1, dash: [2, 1.6]))
        } else {
            context.fill(Path(roundedRect: CGRect(x: x - width / 2, y: top, width: width, height: bottom - top), cornerRadius: width / 2), with: .color(ink))
        }
    }
}

// MARK: - Views

/// A row's own reading, as wide as the legend above the list.
struct BLESignalBar: View {
    @Environment(\.theme) private var t
    let dbm: Int, stale: Bool
    var body: some View {
        Canvas { context, size in
            BLERulerArt.bar(context, size, dbm: dbm, stale: stale, fill: t.signalFill, ink: stale ? t.ink2 : t.ink, rule: t.ink3.opacity(0.6))
        }
        .frame(height: 14).accessibilityHidden(true)
    }
}

/// The words over the ruler, or the numbers under it, each standing where it belongs on the scale.
struct BLEScaleLabels: View {
    enum Kind { case bands, ticks }
    @Environment(\.theme) private var t
    let kind: Kind
    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 16

    private var items: [(text: String, at: CGFloat)] {
        switch kind {
        case .bands: BLEScale.bands.map { ($0.name, (BLEScale.share($0.low) + BLEScale.share($0.high)) / 2) }
        case .ticks: BLEScale.ticks.map { (BLEScale.text($0), BLEScale.share($0)) }
        }
    }
    var body: some View {
        GeometryReader { proxy in
            ForEach(items, id: \.text) { item in
                Text(item.text).typeStyle(.caption).monospacedDigit().fixedSize()
                    .position(x: item.at * proxy.size.width, y: proxy.size.height / 2)
            }
            if kind == .ticks {
                Text("dBm").typeStyle(.caption).fixedSize().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            }
        }
        .foregroundStyle(t.heroInk2)
        .frame(height: height)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityHidden(true)
    }
}

private struct RulerCard: ViewModifier {
    @Environment(\.theme) private var t
    func body(content: Content) -> some View {
        // Feature cards leave 5 pt for the sheet behind them. Taking it off here keeps the scale in line with the rows below.
        content.padding(.leading, Metrics.rowH).padding(.trailing, Metrics.rowH - (t.plane == nil ? 0 : 5)).padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading).featureSurface()
    }
}

/// The page's one legend: what the words mean in dBm, with every device heard standing on it.
struct BLELegend: View {
    @Environment(\.theme) private var t
    let devices: [BLEPeripheralInfo], now: Date, scanning: Bool

    private var marks: [BLERulerArt.Mark] {
        devices.compactMap { d in d.smoothedRSSI.map { BLERulerArt.Mark(dbm: $0, tall: d.isNamed, stale: d.staleFor(now, scanning: scanning) != nil) } }
    }
    private var key: String {
        var words: [String] = []
        if marks.contains(where: \.tall), marks.contains(where: { !$0.tall }) { words.append("Tall marks have a name.") }
        if marks.contains(where: \.stale) { words.append("Dashed marks are old readings.") }
        return words.joined(separator: " ")
    }
    private var spoken: String {
        let counts = BLEScale.bands.reversed().compactMap { band -> String? in
            let n = marks.filter { BLEScale.word($0.dbm) == band.name }.count
            return n == 0 ? nil : "\(n) \(band.name.lowercased())"
        }
        return "Signal scale. " + (counts.isEmpty ? "No readings yet." : counts.joined(separator: ", ") + ".")
    }

    var body: some View {
        let marks = self.marks, key = self.key
        VStack(alignment: .leading, spacing: 5) {
            BLEScaleLabels(kind: .bands)
            Canvas { context, size in
                BLERulerArt.legend(context, size, marks: marks, ink: t.signalOnHero, quiet: t.heroInk2, rule: t.heroInk2.opacity(0.4))
            }
            .frame(height: 38)
            BLEScaleLabels(kind: .ticks)
            if !key.isEmpty { Text(key).typeStyle(.note).foregroundStyle(t.heroInk2).fixedSize(horizontal: false, vertical: true).padding(.top, 4) }
        }
        .modifier(RulerCard())
        .accessibilityElement(children: .ignore).accessibilityLabel(spoken)
    }
}

/// One device's signal: the number, its place on the ruler, and the readings that led up to it.
struct BLESignalCard: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let device: BLEPeripheralInfo, now: Date, scanning: Bool

    private var stale: TimeInterval? { device.staleFor(now, scanning: scanning) }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let dbm = device.smoothedRSSI {
                reading(dbm)
                BLEScaleLabels(kind: .bands)
                Canvas { context, size in
                    BLERulerArt.legend(context, size, marks: [.init(dbm: dbm, stale: stale != nil)], ink: t.heroInk, quiet: t.heroInk2, rule: t.heroInk2.opacity(0.4))
                }
                .frame(height: 24).accessibilityHidden(true)
                BLEScaleLabels(kind: .ticks)
                history
            } else {
                HStack(alignment: .top) {
                    Text("No reading").typeStyle(.title).foregroundStyle(t.heroInk)
                    Spacer(minLength: 8)
                    if device.isDemo { DemoStamp(onDark: true) }
                }
                Text("iOS has not reported a signal value for this device.").typeStyle(.sub).foregroundStyle(t.heroInk2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .modifier(RulerCard())
    }

    private func reading(_ dbm: Int) -> some View {
        let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(BLEScale.text(dbm)).figureStyle(50).foregroundStyle(stale == nil ? t.heroInk : t.heroInk2).contentTransition(.numericText())
                Text("dBm").typeStyle(.sub).foregroundStyle(t.heroInk2)
            }
            .accessibilityElement(children: .ignore).accessibilityLabel(BLEScale.spoken(dbm))
            if typeSize < .xxLarge { Spacer(minLength: 8) }
            VStack(alignment: typeSize >= .xxLarge ? .leading : .trailing, spacing: 3) {
                Text(BLEScale.word(dbm)).typeStyle(.headline).foregroundStyle(t.heroInk).accessibilityHidden(true)
                if device.isDemo { DemoStamp(onDark: true) }
                else { Text(stale.map { "Read " + BLEScale.ago($0) } ?? "Read now").typeStyle(.note).foregroundStyle(t.heroInk2).monospacedDigit() }
            }
        }
        .padding(.bottom, 8)
    }

    @ViewBuilder private var history: some View {
        let values = device.history
        if values.count >= 2, let low = values.min(), let high = values.max() {
            Canvas { context, size in
                BLERulerArt.trace(context, size, history: values, ink: t.signalOnHero, rule: t.heroInk2.opacity(0.45))
            }
            .frame(height: 104).padding(.top, 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Signal history, \(values.count) readings, from \(low) to \(high) dBm")
            Text("\(values.count) readings, at most one a second, newest at the top. \(BLEScale.text(low)) to \(BLEScale.text(high)) dBm.")
                .typeStyle(.note).monospacedDigit().foregroundStyle(t.heroInk2).fixedSize(horizontal: false, vertical: true).padding(.top, 5)
        } else {
            Text("One reading so far. The trace starts with the second.").typeStyle(.note).foregroundStyle(t.heroInk2)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 5)
        }
    }
}
