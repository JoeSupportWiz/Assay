import SwiftUI

// MARK: - What a device is for

/// Worked out from the service types a device announces. Bonjour carries no field that says what a device is.
enum NetPurpose: Int, CaseIterable, Identifiable {
    case printing, media, home, files, web, other
    var id: Int { rawValue }

    init(_ types: Set<String>) {
        func any(_ list: String...) -> Bool { !types.isDisjoint(with: list) }
        if any("_ipp._tcp", "_printer._tcp") { self = .printing }
        // A Mac announces AirPlay too, so what only a computer offers is asked first.
        else if any("_smb._tcp", "_ssh._tcp", "_workstation._tcp") { self = .files }
        else if any("_airplay._tcp", "_raop._tcp", "_googlecast._tcp", "_spotify-connect._tcp") { self = .media }
        else if any("_hap._tcp") { self = .home }
        else if any("_http._tcp", "_https._tcp") { self = .web }
        else { self = .other }
    }

    var title: String {
        switch self {
        case .printing: "Printing"
        case .media: "Sound and video"
        case .home: "Home"
        case .files: "Files and computers"
        case .web: "Web pages"
        case .other: "Other"
        }
    }
    /// nil when the services don't narrow it down.
    var guess: String? {
        switch self {
        case .printing: "Printer"
        case .media: "Speaker or TV"
        case .home: "HomeKit accessory"
        case .files: "Computer or file server"
        case .web, .other: nil
        }
    }
    var symbol: String {
        switch self {
        case .printing: "printer"
        case .media: "hifispeaker"
        case .home: "homekit"
        case .files: "externaldrive"
        case .web: "globe"
        case .other: "dot.radiowaves.left.and.right"
        }
    }
    var hue: ModuleHue {
        switch self {
        case .printing: .butter
        case .media: .lilac
        case .home: .mint
        case .files, .other: .sky
        case .web: .peach
        }
    }
}

extension NetDevice {
    var purpose: NetPurpose { NetPurpose(Set(services.map(\.type))) }
    /// Samples carry "Demo" in their name. On screen the stamp says it instead.
    var shownName: String {
        let mark = "Demo · "
        return isDemo && name.hasPrefix(mark) ? String(name.dropFirst(mark.count)) : name
    }
    var serviceWords: String {
        let titles = services.map { NetServiceKind.title(for: $0.type) }
        guard titles.count > 3 else { return titles.joined(separator: ", ") }
        return titles.prefix(2).joined(separator: ", ") + " and \(titles.count - 2) more"
    }
}

/// One purpose and the devices that serve it, filed behind a coloured tab.
struct NetDeviceGroup: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var tab: CGFloat = 50
    let purpose: NetPurpose, devices: [NetDevice]
    let bonjour: NetBonjourService, probes: NetProbeStore

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if !typeSize.isAccessibilitySize {
                GlyphView(.symbol(purpose.symbol)).foregroundStyle(t.tileInk)
                    .padding(.top, 13).frame(width: tab).frame(maxHeight: .infinity, alignment: .top)
                    .background(t.tile(purpose.hue))
                    .overlay(alignment: .trailing) { Rectangle().fill(t.line).frame(width: 1) }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(purpose.title).typeStyle(.note).fontWeight(.semibold).foregroundStyle(t.ink2)
                    .padding(.horizontal, Metrics.rowH).padding(.top, 13).accessibilityAddTraits(.isHeader)
                SlabRows {
                    ForEach(devices) { device in
                        NavigationLink { NetDeviceView(deviceName: device.name, bonjour: bonjour, probes: probes) } label: {
                            NetDeviceRow(device: device, findings: findings(device))
                        }
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .slabSurface()
    }

    /// What tests already found, so it can be read without opening the device again.
    private func findings(_ device: NetDevice) -> String? {
        var found: [String] = []
        for service in device.services {
            guard let host = service.host, let port = service.port else { continue }
            let key = NetProbeStore.key(host: host, port: port, demo: service.isDemo)
            if let times = probes.latency[key] { found.append(times.medianMs.map { "Connects in \(NetTimes.text($0))" } ?? "No connection") }
            if let info = probes.cert[key]?.info {
                found.append(info.isExpired() ? "Certificate expired" : info.isWeak ? "Weak certificate key" : "Certificate read")
            }
        }
        return found.isEmpty ? nil : found.joined(separator: " · ")
    }
}

private struct NetDeviceRow: View {
    @Environment(\.theme) private var t
    let device: NetDevice, findings: String?

    var body: some View {
        HStack(spacing: Metrics.gap) {
            VStack(alignment: .leading, spacing: 2) {
                Text(device.shownName).typeStyle(.body).fontWeight(.medium)
                Text(device.serviceWords).typeStyle(.sub).foregroundStyle(t.ink2)
                if let findings { Text(findings).typeStyle(.sub).foregroundStyle(t.ink).monospacedDigit() }
                if !device.isPresent {
                    Text("No longer advertised, last seen \(device.lastSeen.ago)").typeStyle(.sub).foregroundStyle(t.ink)
                }
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Chevron()
        }
        .accessibilityElement(children: .combine)
    }
}

extension Date {
    var ago: String { formatted(.relative(presentation: .numeric)) }
}

// MARK: - Tests for one address

/// Everything needed to test one host and port, wherever the address came from.
@MainActor struct NetTarget {
    let host: String, port: UInt16, source: NetProbeStore.Source
    var demo = false
    var demoLatency: [Double?]? = nil
    var demoCert: NetCertInfo? = nil
    var certificate = true
    /// Why the tests are off, or nil when they can run.
    var blocked: String? = nil
    var key: String { NetProbeStore.key(host: host, port: port, demo: demo) }
}

/// The two things Assay can do with an address, each with its answer directly below its button.
struct NetTests: View {
    let target: NetTarget, probes: NetProbeStore

    private var key: String { target.key }
    private var timing: Bool { probes.isRunning(latencyFor: key) }
    private var reading: Bool { probes.isRunning(certFor: key) }
    private var off: Bool { probes.isBusy || target.blocked != nil }

    var body: some View {
        if let refused = probes.notices[key] {
            Slab { Notice(.problem, "Not tested", detail: refused).outcome() }
        } else if let blocked = target.blocked {
            Slab { Notice(.caution, "Tests are off", detail: blocked) }
        } else if probes.isBusy && !timing && !reading {
            Slab { WorkingRow("Another test is running. Assay runs one at a time.") }
        }
        connect
        if target.certificate { certificate }
    }

    private var connect: some View {
        Slab("Connect time", note: "TCP connect time only. It is not an ICMP ping, and a refused connection counts as a loss.", demo: target.demo) {
            RowAction("Connect five times", detail: target.demo ? "A sample. Nothing is contacted." : "One after another. No data is sent.",
                      verb: probes.latency[key] == nil ? "Measure" : "Again") {
                Task { await probes.runLatency(host: target.host, port: target.port, source: target.source, demo: target.demoLatency) }
            }
            .disabled(off)
            if timing {
                VStack(alignment: .leading, spacing: 14) {
                    WorkingRow("Attempt \(min(probes.live.count + 1, 5)) of 5")
                    NetTimesChart(samples: probes.live, losses: probes.liveLosses)
                }
            } else if let result = probes.latency[key] {
                NetTimesResult(result: result, losses: probes.losses[key] ?? [])
            }
        }
        // Focus is still on the button, and the answer appears below it.
        .onChange(of: timing) { was, _ in if was, let result = probes.latency[key] { Voice.say(result.spoken) } }
    }

    private var certificate: some View {
        let result = probes.cert[key]
        return Slab("Certificate", note: certificateNote(result), demo: target.demo) {
            RowAction("Read its certificate", detail: target.demo ? "A sample. Nothing is contacted." : "Then hang up, before asking for anything.",
                      verb: result == nil ? "Read" : "Again") {
                Task { await probes.runCert(host: target.host, port: target.port, source: target.source, demo: target.demoCert) }
            }
            .disabled(off)
            if reading {
                WorkingRow("Reading the certificate")
            } else if let result {
                if let info = result.info {
                    NetCertDetails(info: info, chain: probes.chains[key] ?? [])
                } else {
                    Notice(.problem, "No certificate", detail: result.error ?? "No certificate was received.")
                }
            }
        }
        .onChange(of: reading) { was, _ in
            guard was, let result = probes.cert[key] else { return }
            guard let info = result.info else { return Voice.say("No certificate. \(result.error ?? "None was received.")") }
            let found = NetCertDetails(info: info, chain: []).verdict
            Voice.say([found.title, found.detail].compactMap { $0 }.joined(separator: ". "))
        }
    }

    private func certificateNote(_ result: NetCertResult?) -> String? {
        guard let info = result?.info else { return nil }
        if info.isDemo { return "This certificate is a sample, made up to show the screen. No device was contacted." }
        return "Assay read the certificate, then cancelled the connection. No request or password was sent, and no page was fetched.\n\nNot checked: whether the certificate has been withdrawn, or anything the device serves."
    }
}

// MARK: - Connect time

extension NetLatencyResult {
    var medianMs: Double? {
        let sorted = ok.sorted()
        guard !sorted.isEmpty else { return nil }
        let mid = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2
    }
    var spoken: String {
        let missed = lost > 0 ? " \(lost) of \(samples.count) lost." : ""
        guard let medianMs else { return "No connection." + missed }
        return "\(ok.count == 1 ? "One attempt connected, in" : "Median") \(NetTimes.text(medianMs))." + missed
    }
}

private struct NetTimesResult: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let result: NetLatencyResult, losses: [NetLoss?]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                headline
                Spacer(minLength: 8)
                if !result.isDemo { Tag(style: .observed) }
            }
            if result.ok.count >= 2 {
                NetTimesChart(samples: result.samples, losses: losses, median: result.medianMs)
                let columns = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 8))
                columns {
                    figure("Fastest", result.minMs)
                    figure("Average", result.avgMs)
                    figure("Slowest", result.maxMs)
                }
            }
            if result.lost > 0 {
                Notice(result.ok.isEmpty ? .problem : .caution, "\(result.lost) of \(result.samples.count) lost, \(result.lossPercent)%", detail: reasons)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private var headline: some View {
        if let median = result.medianMs {
            VStack(alignment: .leading, spacing: 0) {
                Text(NetTimes.text(median)).figureStyle(40).foregroundStyle(t.ink)
                Text(result.ok.count == 1 ? "The one attempt that connected" : "Median of \(result.ok.count) connects").typeStyle(.sub).foregroundStyle(t.ink2)
            }
            .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("No connection").typeStyle(.title).foregroundStyle(t.ink)
                Text("Connect time not available").typeStyle(.sub).foregroundStyle(t.ink2)
            }
            .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
        }
    }

    private func figure(_ label: String, _ ms: Double?) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).typeStyle(.note).foregroundStyle(t.ink2)
            Text(NetTimes.text(ms)).typeStyle(.headline).monospacedDigit().foregroundStyle(t.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }

    /// Each reason once, in the order it first happened.
    private var reasons: String {
        var seen: [String] = []
        for loss in losses.compactMap({ $0 }) where !seen.contains(loss.words) { seen.append(loss.words) }
        return seen.joined(separator: "\n")
    }
}

/// Each attempt as its own bar on a scale that starts at zero. Nothing joins them: they are separate connects.
struct NetTimesChart: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption) private var scale: CGFloat = 1
    let samples: [Double?], losses: [NetLoss?]
    var median: Double? = nil
    var expected = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let k = min(scale, 1.35)
            let ink = NetTimes.Ink(bar: t.palette != nil ? t.ink : t.isDark ? Palette.mintDeep : Palette.on, text: t.ink, quiet: t.ink2, line: t.line, font: t.font(.caption))
            Canvas { context, size in
                NetTimes.draw(context, size: size, samples: samples, losses: losses.map { $0?.short }, median: median, expected: expected, scale: k, ink: ink)
            }
            .frame(height: 128 + 40 * k)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityElement().accessibilityLabel(spoken)
            if typeSize.isAccessibilitySize {
                ForEach(samples.indices, id: \.self) { i in
                    ValueRow("Attempt \(i + 1)", samples[i].map { NetTimes.text($0) } ?? reason(i)).accessibilityHidden(true)
                }
            }
        }
    }

    private func reason(_ i: Int) -> String { (losses.indices.contains(i) ? losses[i]?.short : nil) ?? "no reply" }
    private var spoken: String {
        let parts = samples.indices.map { i -> String in
            guard let ms = samples[i] else { return "Attempt \(i + 1): no reply, \(reason(i))" }
            return "Attempt \(i + 1): \(String(format: "%.1f", ms)) milliseconds"
        }
        return parts.isEmpty ? "No attempts finished yet" : parts.joined(separator: ". ")
    }
}

enum NetTimes {
    struct Ink { let bar: Color, text: Color, quiet: Color, line: Color, font: Font }

    static func text(_ ms: Double?) -> String { ms.map { String(format: "%.1f ms", $0) } ?? "Not available" }

    /// The first round number that leaves a little room above the slowest attempt.
    static func roundTop(_ slowest: Double) -> Double {
        let steps: [Double] = [1, 2, 4, 6, 8, 10, 16, 20, 30, 40, 60, 80, 100, 160, 200, 300, 400, 600, 800, 1000, 1600, 2000]
        return steps.first { $0 >= slowest * 1.05 } ?? (slowest * 1.1).rounded(.up)
    }

    static func draw(_ context: GraphicsContext, size: CGSize, samples: [Double?], losses: [String?], median: Double?, expected: Int, scale k: CGFloat, ink: Ink) {
        let top = roundTop(samples.compactMap { $0 }.max() ?? 10)
        let left = (top >= 1000 ? 58 : top >= 100 ? 50 : 42) * k, right = median == nil ? 0 : 52 * k, foot = 34 * k, head = 8 * k
        let plot = CGRect(x: left, y: head, width: max(size.width - left - right, 1), height: max(size.height - head - foot, 1))
        func y(_ ms: Double) -> CGFloat { plot.maxY - plot.height * CGFloat(ms / top) }
        func words(_ s: String, _ colour: Color, _ at: CGPoint, _ anchor: UnitPoint) {
            context.draw(Text(s).font(ink.font.monospacedDigit()).foregroundStyle(colour), at: at, anchor: anchor)
        }
        for value in [0, top / 2, top] {
            var rule = Path()
            rule.move(to: CGPoint(x: plot.minX, y: y(value))); rule.addLine(to: CGPoint(x: plot.maxX, y: y(value)))
            context.stroke(rule, with: .color(value == 0 ? ink.quiet : ink.line), lineWidth: 1)
            words(String(format: "%g", value) + (value == top ? " ms" : ""), ink.quiet, CGPoint(x: left - 6 * k, y: y(value)), .trailing)
        }
        let count = max(expected, samples.count, 1), slot = plot.width / CGFloat(count), width = min(slot * 0.46, 24)
        for (i, sample) in samples.enumerated() {
            let x = plot.minX + slot * (CGFloat(i) + 0.5)
            if let ms = sample {
                let bar = CGRect(x: x - width / 2, y: y(ms), width: width, height: max(plot.maxY - y(ms), 1.5))
                let r = min(4, bar.height / 2)
                context.fill(UnevenRoundedRectangle(topLeadingRadius: r, topTrailingRadius: r).path(in: bar), with: .color(ink.bar))
                words(String(format: "%.1f", ms), ink.text, CGPoint(x: x, y: plot.maxY + 5 * k), .top)
            } else {
                // Nothing was measured, so there is only the outline of where a bar would stand.
                let gap = CGRect(x: x - width / 2, y: plot.minY, width: width, height: plot.height)
                context.stroke(Path(roundedRect: gap, cornerRadius: 4), with: .color(ink.quiet), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                let why = (losses.indices.contains(i) ? losses[i] : nil) ?? "lost"
                for (row, word) in why.split(separator: " ").enumerated() {
                    words(String(word), ink.text, CGPoint(x: x, y: plot.maxY + (5 + 13 * CGFloat(row)) * k), .top)
                }
            }
        }
        if let median {
            var line = Path()
            line.move(to: CGPoint(x: plot.minX, y: y(median))); line.addLine(to: CGPoint(x: plot.maxX + 3, y: y(median)))
            context.stroke(line, with: .color(ink.text), lineWidth: 1.5)
            words("median", ink.text, CGPoint(x: plot.maxX + 6, y: y(median)), .leading)
        }
    }
}

// MARK: - Certificate

private struct NetCertDetails: View {
    @Environment(\.theme) private var t
    let info: NetCertInfo, chain: [NetCertLink]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Notice(verdict.kind, verdict.title, detail: verdict.detail)
            if !info.isDemo { Tag(style: .observed).padding(.leading, 38) }
        }
        NetChain(links: chain.isEmpty ? [NetCertLink(id: 0, info: info, sha256: "")] : chain).padding(.vertical, 4)
        ValueRow("Dates", dates)
        ValueRow("Key", key)
        ValueRow("Self-signed", info.selfSigned ? "Yes" : "No")
        ValueRow("Trusted by this iPhone", info.trustedByDevice.map { $0 ? "Yes" : "No" } ?? "Not evaluated")
        if !chain.isEmpty {
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(chain) { link in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(link.info.subject).typeStyle(.sub).foregroundStyle(t.ink)
                            Text(link.sha256).typeStyle(.monoSmall).foregroundStyle(t.ink2).textSelection(.enabled)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } label: { Text("SHA-256 fingerprints").typeStyle(.body).foregroundStyle(t.ink) }
        }
    }

    private var dates: String {
        if info.isExpired() { return expired }
        if info.notYetValid() { return "Not yet valid" }
        guard let days = info.daysLeft() else { return "Not available" }
        return "In date, \(days) day\(days == 1 ? "" : "s") left"
    }
    private var expired: String {
        let days = -(info.daysLeft() ?? 0)
        return days < 1 ? "Expired today" : "Expired \(days) day\(days == 1 ? "" : "s") ago"
    }
    private var key: String {
        let size = info.keyBits.map { ", \($0)-bit" } ?? ""
        return info.keyType + size + (info.isWeak ? ", weak" : "")
    }

    /// The worst thing found is the headline. Everything else follows it.
    var verdict: (kind: Notice.Kind, title: String, detail: String?) {
        var found: [(Notice.Kind, String)] = []
        if info.isExpired() { found.append((.problem, expired)) }
        if info.notYetValid(), let start = info.notBefore { found.append((.caution, "Not valid until \(start.formatted(NetChain.day))")) }
        if info.isWeak { found.append((.caution, "Weak key")) }
        if info.selfSigned { found.append((.caution, "Signed by itself")) }
        else if info.trustedByDevice == false { found.append((.caution, "Not trusted by this iPhone")) }
        guard let first = found.first else {
            if info.notAfter == nil { return (.info, "Dates not available", nil) }
            if info.trustedByDevice == true { return (.success, "In date and trusted", dates + ".") }
            return (.info, "In date, trust not evaluated", nil)
        }
        var rest = found.dropFirst().map { $0.1 }
        if info.isWeak { rest.append("RSA keys under 2048 bits count as weak") }
        if info.selfSigned { rest.append("No one else vouches for the name on it") }
        else if first.1.hasPrefix("Not trusted") { rest.append("It can’t vouch for who issued the certificate, or for the name on it") }
        return (first.0, first.1, rest.isEmpty ? nil : rest.joined(separator: ". ") + ".")
    }
}

/// The chain from the device's own certificate down to its root. Solid marks were read. A dashed one is only named by the one above it.
private struct NetChain: View {
    static let day: Date.FormatStyle = .dateTime.day().month(.abbreviated).year()
    @Environment(\.theme) private var t
    let links: [NetCertLink]

    var body: some View {
        let issuer = links.last.flatMap { $0.info.selfSigned ? nil : $0.info.issuer }
        VStack(alignment: .leading, spacing: 0) {
            ForEach(links) { link in
                let last = link.id == links.last?.id
                node(role(link, last: last), link.info.subject, dates(link.info), read: true, next: !last ? .solid : issuer != nil ? .dashed : nil)
            }
            if let issuer { node("Named as issuer", issuer, "Its certificate wasn’t in the chain.", read: false, next: nil) }
        }
        .accessibilityElement(children: .contain).accessibilityLabel("Certificate chain, from the device to its root")
    }

    private enum Rail { case solid, dashed }

    private func node(_ role: String, _ name: String, _ detail: String, read: Bool, next: Rail?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(role).typeStyle(.note).foregroundStyle(t.ink2)
            Text(name).typeStyle(.headline).foregroundStyle(t.ink).textSelection(.enabled)
            Text(detail).typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit()
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 38).padding(.bottom, next == nil ? 0 : 18)
        .background(alignment: .topLeading) {
            VStack(spacing: 4) {
                EvidenceMark(kind: read ? .observed : .unknown, base: 14).foregroundStyle(t.ink)
                if let next {
                    RailLine().stroke(t.ink2, style: StrokeStyle(lineWidth: 1.5, dash: next == .dashed ? [3, 3] : [])).frame(width: 1.5)
                }
            }
            .padding(.top, 2).frame(width: 26)
        }
        .accessibilityElement(children: .combine)
    }

    private func role(_ link: NetCertLink, last: Bool) -> String {
        if link.id == 0 { return link.info.selfSigned ? "The device, signed by itself" : "The device" }
        return link.info.selfSigned && last ? "Root, signed by itself" : "Signs the one above"
    }
    private func dates(_ info: NetCertInfo) -> String {
        guard let start = info.notBefore, let end = info.notAfter else { return "Dates not available" }
        return "\(start.formatted(Self.day)) to \(end.formatted(Self.day))"
    }
}

private struct RailLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.midX, y: rect.minY)); $0.addLine(to: CGPoint(x: rect.midX, y: rect.maxY)) }
    }
}

// MARK: - Consent

/// Read before anything is sent. Only Continue records the answer.
struct NetScopeSheet: View {
    @Environment(\.theme) private var t
    let scope: NetScope
    @Binding var isPresented: Bool
    @State private var confirmed = false

    var body: some View {
        SheetPage {
            Page("Before you start", second: "Only networks you own or are allowed to test.") {
                Slab("What Assay contacts", note: "Nothing more. Nothing is sent until you press a button or open a device.") {
                    line("Devices that announce themselves", "It listens for \(NetServiceKind.all.count) kinds of Bonjour advert on this network.", "dot.radiowaves.left.and.right")
                    line("A device you open", "One connect to each service it announces, to look up the address.", "hand.tap")
                    line("An address you test", "Five TCP connects to time it, or one connection to read its TLS certificate.", "stopwatch")
                }
                Slab("What it never does") {
                    never("No port scanning")
                    never("No password or credential guessing")
                    never("No exploit attempts")
                }
                Slab(note: "iOS does not let apps read the Wi-Fi name, so this choice is remembered once for the app, not per network. You can reset it from the Local network screen.") {
                    Toggle("I’m allowed to inspect this network", isOn: $confirmed)
                }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Not now") { isPresented = false } } }
            .pinned {
                if !confirmed { BarNote("Turn on the switch above to continue.") }
                Button("Continue") { scope.accept(); isPresented = false }.buttonStyle(PrimaryButtonStyle()).disabled(!confirmed)
            }
        }
        .interactiveDismissDisabled(true)
    }

    private func line(_ title: String, _ detail: String, _ symbol: String) -> some View {
        RowLabel(title, detail: detail, glyph: .symbol(symbol)).foregroundStyle(t.ink).hairline(from: Metrics.glyphInset)
    }
    private func never(_ title: String) -> some View {
        RowLabel(title, glyph: .symbol("nosign")).foregroundStyle(t.ink).hairline(from: Metrics.glyphInset)
    }
}

// MARK: - Report

/// The report as it stood when it was asked for. Looking and testing carry on behind the sheet.
struct NetReportCopy: Identifiable {
    let id = UUID()
    let text: String, demo: Bool
}

struct NetReportSheet: View {
    @Environment(\.dismiss) private var dismiss
    let report: NetReportCopy

    var body: some View {
        SheetPage {
            Page("Network report", second: "Shared exactly as shown.") {
                VStack(alignment: .leading, spacing: 14) {
                    Slip(tail: .none, draft: report.demo) { SlipText(report.text) } stub: { EmptyView() }
                    NoteText("Names every device found and what it announces, with addresses and results for those you opened or tested. An address you typed yourself isn’t in it.")
                }
            }
            .pinned {
                ShareLink(item: report.text, subject: Text("Assay network report")) { Text("Share the report") }.buttonStyle(PrimaryButtonStyle())
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
        }
    }
}
