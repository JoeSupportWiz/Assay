import SwiftUI
import UIKit

/// What is on this network, as far as it says so itself. Owns the browser, the tests and the consent for the screens it opens.
struct NetworkRootView: View {
    @Environment(\.theme) private var t
    @Environment(\.scenePhase) private var scenePhase

    @State private var scope = NetScope()
    @State private var bonjour = NetBonjourService()
    @State private var probes = NetProbeStore()
    @State private var showScope = false
    /// Asked once per visit. Coming back from a device isn't a new one.
    @State private var offered = false
    @State private var typing = false
    @State private var report: NetReportCopy?

    private var demoLaunch: Bool { AssayPreviewArguments.has("-uiDemo") }
    private var looking: Bool { bonjour.isBrowsing || bonjour.paused }

    var body: some View {
        // CI photographs a device by opening straight on it. Nothing else takes this path.
        if AssayPreviewArguments.state("network-speaker") { preview("Demo · Kitchen speaker") }
        else if AssayPreviewArguments.state("network-lost") { preview("Demo · Hallway camera") }
        else if AssayPreviewArguments.state("network-expired") { preview("Demo · File server") }
        else { page }
    }

    private func preview(_ name: String) -> some View {
        NetDeviceView(deviceName: name, bonjour: bonjour, probes: probes, testsAtOnce: true).onAppear { bonjour.setDemo(true) }
    }

    private var page: some View {
        let devices = bonjour.devices
        let real = devices.filter { !$0.isDemo }, samples = devices.filter(\.isDemo)
        return Page("Local network", second: fact(real), hue: .mint, art: .network) {
            VStack(alignment: .leading, spacing: Metrics.gap) {
                status(empty: real.isEmpty)
                groups(real)
                if !real.isEmpty { NoteText("Assay looks up a device’s address when you open it, not before.") }
            }
            if !samples.isEmpty {
                VStack(alignment: .leading, spacing: Metrics.gap) {
                    HStack(spacing: 8) { SectionTitle("Sample devices"); DemoStamp() }
                    groups(samples)
                }
            }
            NetAddressEntry(probes: probes, accepted: scope.accepted, shutOut: bonjour.permission == .denied, typing: $typing)
            access
            NoteText("iOS gives apps no ARP table, no ping or ICMP and no raw sockets. This is Bonjour browsing, a TCP connect and TLS inspection. It is not an Nmap equivalent, and it only sees devices that advertise themselves.")
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: share) { Label("Share report", systemImage: "square.and.arrow.up") }.disabled(devices.isEmpty)
            }
        }
        .pinned { if !typing { action } }
        .animation(Motion.settle, value: devices.map { "\($0.id) \($0.isPresent)" })
        .animation(Motion.settle, value: looking)
        .sheet(isPresented: $showScope) { NetScopeSheet(scope: scope, isPresented: $showScope).environment(\.theme, t) }
        .sheet(item: $report) { NetReportSheet(report: $0).environment(\.theme, t) }
        .onAppear {
            if demoLaunch { bonjour.setDemo(true) }
            bonjour.screenAppeared()
            if !scope.accepted, !offered, !demoLaunch || AssayPreviewArguments.state("network-scope") { offered = true; showScope = true }
        }
        .task {
            // CI only. A sheet can't open while its page is still sliding in.
            if AssayPreviewArguments.state("network-report") { try? await Task.sleep(for: .milliseconds(700)); share() }
            if AssayPreviewArguments.state("network-late") { bonjour.setDemo(false); try? await Task.sleep(for: .seconds(4)); bonjour.setDemo(true) }
        }
        .onDisappear { bonjour.screenDisappeared() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { bonjour.pause() } else if scope.accepted { bonjour.resume() }
        }
    }

    private func share() {
        report = NetReportCopy(text: NetReport.text(devices: bonjour.devices, probes: probes, demo: bonjour.demoEnabled), demo: bonjour.demoEnabled)
    }

    // MARK: What was found

    private func fact(_ real: [NetDevice]) -> String {
        guard !real.isEmpty else {
            if bonjour.permission == .denied { return "iOS is keeping Assay out." }
            if looking { return "Listening for devices." }
            return bonjour.startedAt == nil ? "Assay hasn’t looked yet." : "No devices answered."
        }
        let here = real.filter(\.isPresent), gone = real.count - here.count
        if here.isEmpty { return gone == 1 ? "1 device, no longer here." : "\(gone) devices, none here now." }
        let services = here.reduce(0) { $0 + $1.services.filter(\.isPresent).count }
        return "\(here.count.of("device")), \(services.of("service"))." + (gone > 0 ? " \(gone) no longer here." : "")
    }

    @ViewBuilder private func status(empty: Bool) -> some View {
        if empty { plate } else if looking { Slab { WorkingRow("Listening for more") } }
        if !empty, bonjour.permission == .denied {
            Slab { Notice(.problem, "Local Network is off", detail: "This list is from before. Turn on Local Network for Assay in Settings to look again.") }
        }
        if let error = bonjour.lastError, bonjour.permission != .denied, bonjour.wifiUp != false { Slab { Notice(.caution, "The look was held up", detail: error) } }
        if !bonjour.failedTypes.isEmpty, bonjour.failedTypes.count < NetServiceKind.all.count {
            let names = bonjour.failedTypes.map { NetServiceKind.title(for: $0) }.joined(separator: ", ")
            Slab { Notice(.caution, "Some kinds weren’t searched", detail: "iOS refused \(names). The other \(NetServiceKind.all.count - bonjour.failedTypes.count) kinds were searched.") }
        }
    }

    /// Each empty state has its own cause and its own way out.
    @ViewBuilder private var plate: some View {
        if !scope.accepted {
            EmptyPlate("Confirm this network first", detail: "First read what Assay contacts, and confirm that you may inspect this network.")
        } else if bonjour.permission == .denied {
            EmptyPlate("Local Network is off", detail: "Turn on Local Network for Assay in Settings, then come back. Assay looks again by itself.") {
                Button("Look again") { bonjour.start() }.buttonStyle(SmallButtonStyle())
            }
        } else if bonjour.wifiUp == false, bonjour.startedAt != nil {
            EmptyPlate(looking ? "Not on Wi-Fi" : "Wi-Fi was off", detail: looking ? "Join the Wi-Fi network your devices are on. Assay is still listening." : "This iPhone wasn’t on Wi-Fi during the last look. Join the network your devices are on, then look again.")
        } else if looking {
            Slab(note: "Devices appear here as they announce themselves. If iOS asks for Local Network access, Assay needs it to hear them.") {
                WorkingRow("Listening for \(NetServiceKind.all.count) kinds of service")
            }
        } else if bonjour.startedAt == nil {
            EmptyPlate("Nothing to show yet", detail: "Assay listens for printers, speakers, hubs and web pages that announce themselves. iOS asks for Local Network access the first time.")
        } else {
            EmptyPlate("Nothing answered", detail: "No device announced itself. It may be asleep, the network may keep devices apart, or Local Network may be off for Assay in Settings.")
        }
    }

    private func groups(_ devices: [NetDevice]) -> some View {
        ForEach(NetPurpose.allCases) { purpose in
            let members = devices.filter { $0.purpose == purpose }
            if !members.isEmpty { NetDeviceGroup(purpose: purpose, devices: members, bonjour: bonjour, probes: probes) }
        }
    }

    // MARK: The one thing to do next

    @ViewBuilder private var action: some View {
        if !scope.accepted {
            Button("Review and confirm") { showScope = true }.buttonStyle(PrimaryButtonStyle())
        } else if bonjour.permission == .denied {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .buttonStyle(PrimaryButtonStyle())
        } else if looking {
            Button("Stop looking") { bonjour.stop() }.buttonStyle(SecondaryButtonStyle())
        } else {
            Button(bonjour.startedAt == nil ? "Look for devices" : "Look again") { bonjour.start() }.buttonStyle(PrimaryButtonStyle())
        }
    }

    // MARK: Access

    private var access: some View {
        Slab("Access", note: "Assay only looks at networks you own or are allowed to test. No port scanning, no credential guessing, no exploit attempts.") {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("Local Network").typeStyle(.body).foregroundStyle(t.ink)
                    Spacer(minLength: 8)
                    permissionTag
                }
                Text("iOS has no way to read the setting, so this status is inferred from whether browsing works. Assay uses Local Network for this page, and for an AI on your own computer if you set one up.")
                    .typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            if scope.accepted {
                RowAction("You may inspect this network", detail: "Confirmed by you, once for the app", verb: "Reset", role: .destructive,
                          asking: RowQuestion(title: "Reset your confirmation?",
                                              message: "This clears the list and every test result. Assay asks you again before it looks at a network.",
                                              verb: "Reset and stop looking")) {
                    bonjour.stop()
                    // Opening a listed device looks up its address, so the list can't outlive the permission to do that.
                    bonjour.clearResults()
                    probes = NetProbeStore()
                    scope.reset()
                }
            }
            Toggle(isOn: Binding(get: { bonjour.demoEnabled }, set: { bonjour.setDemo($0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sample devices").typeStyle(.body)
                    Text("Six made-up devices, one with an expired certificate and one with a weak key. Nothing is sent for them.").typeStyle(.sub).foregroundStyle(t.ink2)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var permissionTag: some View {
        switch bonjour.permission {
        case .notChecked: Tag(style: .unknown, text: "Not checked")
        case .checking: Tag(style: .unknown, text: "Not known yet")
        case .allowedInferred: Tag(style: .inferred(nil), text: "On, inferred")
        case .denied: Tag(style: .caution, text: "Off")
        }
    }
}

// MARK: - A device

struct NetDeviceView: View {
    @Environment(\.theme) private var t
    let deviceName: String
    let bonjour: NetBonjourService, probes: NetProbeStore
    var testsAtOnce = false
    @State private var chosen: String?

    var body: some View {
        if let device = bonjour.device(named: deviceName) {
            Page(device.shownName, second: second(device), hue: device.purpose.hue) {
                let service = current(device)
                announced(device, current: service)
                if let service { tests(service) }
                NoteText("TCP connect time and TLS inspection only. No ping, no ARP, no port scan.")
            }
            .onAppear {
                bonjour.screenAppeared()
                bonjour.resolveAll(inDevice: deviceName)
            }
            .onDisappear { bonjour.screenDisappeared() }
            .animation(Motion.settle, value: device.services.map(\.resolve))
            .animation(Motion.settle, value: chosen)
            .animation(Motion.settle, value: probes.activeKey)
            // The first service with an address stays chosen. A slower lookup must not swap the tests out from under a finger.
            .onChange(of: device.services.first { $0.hostPortKey != nil }?.id, initial: true) { _, usable in if chosen == nil { chosen = usable } }
            .task { if testsAtOnce { await runSamples(device) } }
        } else {
            Page(deviceName) {
                EmptyPlate("This device is no longer in the list.", detail: "Go back and look again. It returns when it next announces itself.")
            }
        }
    }

    private func second(_ device: NetDevice) -> String {
        if device.isDemo { return "Simulated sample. Not a real device." }
        if !device.isPresent { return "No longer advertised, last seen \(device.lastSeen.ago)." }
        return "\(device.count) service\(device.count == 1 ? "" : "s"), last seen \(device.lastSeen.ago)."
    }

    private func current(_ device: NetDevice) -> NetFoundService? {
        device.services.first { $0.id == chosen } ?? device.services.first { $0.hostPortKey != nil } ?? device.services.first
    }

    // MARK: What it says about itself

    private func announced(_ device: NetDevice, current: NetFoundService?) -> some View {
        Slab("What it announced", note: device.count > 1 ? "Choose the service to test." : nil, demo: device.isDemo) {
            if let guess = device.purpose.guess {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(guess).typeStyle(.body).foregroundStyle(t.ink)
                        Text("Worked out from its services").typeStyle(.sub).foregroundStyle(t.ink2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Tag(style: .inferred(nil))
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(device.services) { service in
                if device.count > 1 {
                    let selected = service.id == current?.id
                    Button { chosen = service.id } label: {
                        HStack(spacing: Metrics.gap) { NetServiceLabel(service: service); ChoiceMark(selected: selected) }
                    }
                    .accessibilityAddTraits(selected ? .isSelected : [])
                } else {
                    NetServiceLabel(service: service)
                }
            }
            DisclosureGroup { details(device) } label: { Text("Raw details").typeStyle(.body).foregroundStyle(t.ink) }
        }
    }

    /// Facts that are the same for every service are said once.
    private func details(_ device: NetDevice) -> some View {
        let domains = Set(device.services.map(\.domain)).sorted(), interfaces = Set(device.services.map(\.interface)).sorted()
        return VStack(alignment: .leading, spacing: 14) {
            ValueRow("Domain", domains.joined(separator: ", "))
            ValueRow("Interface", interfaces.joined(separator: ", "))
            ValueRow("Last seen", device.lastSeen.ago)
            ForEach(device.services) { service in
                VStack(alignment: .leading, spacing: 3) {
                    Text(service.type).typeStyle(.mono).foregroundStyle(t.ink).textSelection(.enabled)
                    Text(service.txtKeys.isEmpty ? "TXT keys: none advertised" : "TXT keys: \(service.txtKeys.joined(separator: ", "))")
                        .typeStyle(.sub).foregroundStyle(t.ink2).textSelection(.enabled)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: What can be done with it

    @ViewBuilder private func tests(_ service: NetFoundService) -> some View {
        switch service.resolve {
        case .idle:
            Slab("Address") { RowAction("Not looked up yet", detail: "One connect to the service", verb: "Look up") { bonjour.retryResolve(id: service.id) } }
        case .resolving:
            Slab("Address") { WorkingRow("Looking up the address") }
        case .failed(let message):
            Slab("Address") {
                Notice(.caution, "Address not found", detail: message)
                RowAction("Look it up again", verb: "Try again") { bonjour.retryResolve(id: service.id) }
            }
        case .resolved:
            if let host = service.host, let port = service.port {
                Slab {
                    ValueRow("Host", host, mono: true)
                    ValueRow("Port", String(port), mono: true)
                }
                NetTests(target: target(service, host, port), probes: probes)
            }
        }
    }

    private func target(_ service: NetFoundService, _ host: String, _ port: UInt16) -> NetTarget {
        let gone = !service.isPresent && !service.isDemo
        return NetTarget(host: host, port: port, source: .discovered, demo: service.isDemo, demoLatency: service.demoLatency, demoCert: service.demoCert,
                         certificate: (service.kind?.tlsCapable ?? false) || port == 443,
                         blocked: gone ? "This service is no longer advertised, last seen \(service.lastSeen.ago). They come back when it does." : nil)
    }

    private func runSamples(_ device: NetDevice) async {
        guard let service = device.services.first(where: \.isDemo), let host = service.host, let port = service.port else { return }
        await probes.runLatency(host: host, port: port, source: .discovered, demo: service.demoLatency)
        if let cert = service.demoCert { await probes.runCert(host: host, port: port, source: .discovered, demo: cert) }
    }
}

private struct NetServiceLabel: View {
    @Environment(\.theme) private var t
    let service: NetFoundService

    var body: some View {
        HStack(spacing: Metrics.gap) {
            VStack(alignment: .leading, spacing: 2) {
                Text(NetServiceKind.title(for: service.type)).typeStyle(.body).foregroundStyle(t.ink)
                if !service.isPresent && !service.isDemo { Text("No longer advertised").typeStyle(.sub).foregroundStyle(t.ink2) }
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if !service.isDemo { Tag(style: .observed) }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - A typed address

/// The field on the network page. It only checks what was typed; the tests are on the next screen, each behind its own button.
private struct NetAddressEntry: View {
    private enum Field { case host, port }
    @Environment(\.theme) private var t
    let probes: NetProbeStore, accepted: Bool, shutOut: Bool
    @Binding var typing: Bool
    @State private var host = ""
    @State private var portText = "443"
    @FocusState private var focus: Field?

    private var cleanHost: String { host.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var verdict: NetAddressPolicy.Verdict { NetAddressPolicy.check(host) }
    private var port: UInt16? { UInt16(portText.trimmingCharacters(in: .whitespaces)).flatMap { $0 > 0 ? $0 : nil } }

    var body: some View {
        Slab("Type an address", note: "Assay refuses public addresses. It runs one test at a time, never sends credentials, and never scans ports.") {
            FieldRow("Address", hint: hostHint) {
                TextField("Address", text: $host, prompt: Text("192.168.1.20 or printer.local").foregroundStyle(t.ink2))
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    .focused($focus, equals: .host).submitLabel(.next).onSubmit { focus = .port }
            }
            FieldRow("Port", hint: port == nil ? "Enter a port from 1 to 65535." : nil) {
                TextField("Port", text: $portText, prompt: Text("443").foregroundStyle(t.ink2))
                    .keyboardType(.numberPad).monospacedDigit().focused($focus, equals: .port)
            }
            if !accepted {
                Text("Confirm that you may inspect this network first, with the button below.").typeStyle(.sub).foregroundStyle(t.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else if shutOut {
                Text("Local Network is off for Assay, so no test can reach an address. Turn it on in Settings first.").typeStyle(.sub).foregroundStyle(t.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let checked = verdict.host, let port {
                NavigationLink { NetAddressView(host: checked, port: port, about: verdict.reason, probes: probes) } label: {
                    RowLabel("Open the tests", detail: "Nothing is sent until you start one.", accessory: .chevron)
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { focus = nil } }
        }
        .onChange(of: focus) { _, now in typing = now != nil }
        .onAppear { if AssayPreviewArguments.state("network-typed") { host = "192.168.1.20" } }
    }

    /// While typing, the hint says what is accepted. The refusal waits until the person has finished.
    private var hostHint: String {
        if verdict.allowed { return verdict.reason }
        if cleanHost.isEmpty || focus == .host { return "Private addresses (10.x, 172.16–31.x, 192.168.x), link-local addresses and .local names only." }
        return verdict.reason
    }
}

private struct NetAddressView: View {
    let host: String, port: UInt16, about: String, probes: NetProbeStore
    var body: some View {
        Page(host, second: "Port \(String(port)). \(about)", hue: .mint) {
            NetTests(target: NetTarget(host: host, port: port, source: .manual), probes: probes)
            NoteText("The certificate check needs a service that speaks TLS on this port.")
        }
        .animation(Motion.settle, value: probes.activeKey)
    }
}
