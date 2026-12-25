import SwiftUI
import UIKit

// MARK: - Who is broadcasting nearby

struct BluetoothRootView: View {
    @Environment(\.theme) private var t
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var scanner = BLEScanner()
    @State private var query = ""
    @State private var sort = Sort.strongest
    @State private var onlyNamed = false
    @State private var onlyConnectable = false
    @State private var allUnnamed = false
    /// Places from the last time the list was sorted. Signals change twice a second; rows should not.
    @State private var places: [UUID: Int] = [:]
    @State private var export: BLELogCopy?
    @State private var preview: UUID?

    private enum Sort: String, CaseIterable { case strongest = "Strongest first", name = "By name", newest = "Newest first" }
    private struct SortKey: Equatable { let sort: Sort, scanning: Bool, demo: Bool }

    var body: some View {
        Page("Bluetooth", second: second, hue: .sky, art: .bluetooth) {
            if blocked { radio }
            if !scanner.peripherals.isEmpty { devices } else if !blocked { nothing }
            samples
            if !blocked || !scanner.peripherals.isEmpty { limits }
        }
        .pinned { action }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { export = BLELogCopy(scanner) } label: { Label("Export log", systemImage: "square.and.arrow.up") }
                    .disabled(!hasLog)
            }
        }
        .sheet(item: $export) { BLELogSheet(log: $0).environment(\.theme, t) }
        .navigationDestination(item: $preview) { BLEDeviceView(scanner: scanner, deviceID: $0) }
        .onAppear {
            if AssayPreviewArguments.values.contains("-uiDemo") { scanner.setDemo(true) }
            scanner.rootAppeared()
        }
        .onDisappear { scanner.rootDisappeared() }
        .onChange(of: scenePhase) { _, phase in
            // Not for .inactive: iOS calls it that under its own pairing request and under Control Centre too.
            if phase == .active { scanner.appBecameActive() } else if phase == .background { scanner.appLeft() }
        }
        .task(id: SortKey(sort: sort, scanning: scanner.isScanning, demo: scanner.demoMode)) { await keepPlaces() }
        .task { await showPreview() }
    }

    // MARK: Words

    private var blocked: Bool { !scanner.demoMode && scanner.authState != .poweredOn }
    private var hasLog: Bool { !scanner.peripherals.isEmpty || !scanner.readings.isEmpty || scanner.events.contains { $0.deviceID != nil } }

    private var second: String {
        let all = scanner.peripherals, count = all.count, named = all.filter(\.isNamed).count
        if scanner.demoMode { return "\(count) sample devices, \(named) named. Nothing is being scanned." }
        switch scanner.authState {
        case .off: return "Bluetooth is off."
        case .unauthorized: return "Permission denied."
        case .unsupported: return "Not available here."
        case .notStarted, .resetting, .unknown: return "Starting."
        case .poweredOn: break
        }
        if count == 0 { return scanner.isScanning ? "Listening." : "Not scanning." }
        return scanner.isScanning ? "\(count) nearby, \(named) named." : "Scan stopped. \(count) heard, \(named) named."
    }

    // MARK: The scan

    @ViewBuilder private var action: some View {
        if scanner.demoMode {
            Button("Leave samples and scan") { leaveSamples() }.buttonStyle(SecondaryButtonStyle())
        } else {
            switch scanner.authState {
            case .unauthorized:
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .buttonStyle(PrimaryButtonStyle())
            case .off, .unsupported, .resetting, .unknown: EmptyView()
            case .poweredOn, .notStarted:
                if scanner.isScanning { Button("Stop scan") { scanner.stopScan(byUser: true) }.buttonStyle(SecondaryButtonStyle()) }
                else { Button("Start scan") { scanner.startScan() }.buttonStyle(PrimaryButtonStyle()) }
            }
        }
    }

    private func leaveSamples() {
        scanner.setDemo(false)
        // Asking to scan also undoes an earlier Stop scan.
        if !scanner.isScanning { scanner.startScan() }
    }

    @ViewBuilder private var radio: some View {
        switch scanner.authState {
        case .off:
            EmptyPlate("Bluetooth is off", detail: "Turn Bluetooth on in Control Centre or Settings. Scanning starts by itself once it is on.")
        case .unauthorized:
            EmptyPlate("Bluetooth permission denied", detail: "Assay was not allowed to use Bluetooth. Allow it in Settings to scan. Assay only scans while this screen is open.")
        case .unsupported:
            EmptyPlate("Bluetooth is not available here", detail: "This device or the iOS Simulator has no Bluetooth hardware. The sample devices show how the screen works.") {
                Button("Show sample devices") { scanner.setDemo(true) }.buttonStyle(SmallButtonStyle(tone: .strong)).padding(.top, 4)
            }
        case .notStarted, .unknown, .resetting, .poweredOn:
            Slab { WorkingRow("Starting Bluetooth…") }
        }
    }

    @ViewBuilder private var nothing: some View {
        if scanner.isScanning {
            EmptyPlate("Nothing heard yet", detail: "Assay is scanning. Move closer to a device that is switched on.")
        } else {
            EmptyPlate("No devices", detail: "Start a scan to look for nearby Bluetooth Low Energy devices.")
        }
    }

    // MARK: Devices

    private var devices: some View {
        // Ages keep counting after the scan has stopped.
        TimelineView(.periodic(from: .now, by: 5)) { time in
            VStack(alignment: .leading, spacing: Metrics.section) {
                VStack(alignment: .leading, spacing: 14) {
                    BLELegend(devices: scanner.peripherals, now: time.date, scanning: scanner.isScanning)
                    SearchField("Name, UUID or service", text: $query)
                    chips
                }
                groups(time.date)
            }
        }
    }

    private var chips: some View {
        ChipRow {
            Menu {
                Picker("Sort", selection: $sort) { ForEach(Sort.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
            } label: {
                HStack(spacing: 6) { Text(sort.rawValue); Image(systemName: "chevron.down").font(.caption.weight(.bold)).accessibilityHidden(true) }
            }
            .menuStyle(.button).buttonStyle(ChipStyle(selected: false)).accessibilityLabel("Sort, \(sort.rawValue)")
            Button("Named") { onlyNamed.toggle() }.buttonStyle(ChipStyle(selected: onlyNamed))
            Button("Connectable") { onlyConnectable.toggle() }.buttonStyle(ChipStyle(selected: onlyConnectable))
        }
    }

    @ViewBuilder private func groups(_ now: Date) -> some View {
        let found = listed
        let pins = found.filter { scanner.isPinned($0.id) }, rest = found.filter { !scanner.isPinned($0.id) }
        let named = rest.filter(\.isNamed), unnamed = rest.filter { !$0.isNamed }
        let quiet = scanner.demoMode ? 0 : scanner.pinned.filter { id in !BLEDemo.isDemoID(id) && !scanner.peripherals.contains { $0.id == id } }.count
        if found.isEmpty {
            EmptyPlate("No match", detail: query.isEmpty ? "None of these devices fits the filters." : "Nothing here matches “\(query)”.") {
                Button("Show all devices") { query = ""; onlyNamed = false; onlyConnectable = false }.buttonStyle(SmallButtonStyle()).padding(.top, 4)
            }
        }
        if !pins.isEmpty || quiet > 0 {
            Slab("Pinned", note: quiet > 0 && !pins.isEmpty ? unheard(quiet) : nil) {
                ForEach(pins) { row($0, now) }
                if pins.isEmpty { Text(unheard(quiet)).typeStyle(.sub).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true) }
            }
        }
        if !named.isEmpty { Slab("Named") { ForEach(named) { row($0, now) } } }
        if !unnamed.isEmpty {
            // A busy room has dozens of these, all alike.
            let shown = allUnnamed || unnamed.count <= 8 ? unnamed : Array(unnamed.prefix(6))
            Slab("No name sent") {
                ForEach(shown) { row($0, now) }
                if shown.count < unnamed.count { Button("Show \(unnamed.count - shown.count) more") { allUnnamed = true } }
            }
        }
    }

    private func unheard(_ count: Int) -> String {
        count == 1 ? "1 pinned device has not been heard in this scan." : "\(count) pinned devices have not been heard in this scan."
    }

    private func row(_ p: BLEPeripheralInfo, _ now: Date) -> some View {
        let pinned = scanner.isPinned(p.id), verb = pinned ? "Unpin" : "Pin"
        return NavigationLink { BLEDeviceView(scanner: scanner, deviceID: p.id) } label: {
            BLEDeviceRow(device: p, stale: p.staleFor(now, scanning: scanner.isScanning))
        }
        .contextMenu {
            Button { scanner.togglePin(p.id) } label: { Label(verb, systemImage: pinned ? "pin.slash" : "pin") }
        }
        .accessibilityAction(named: verb) { scanner.togglePin(p.id) }
    }

    // MARK: Order

    private var listed: [BLEPeripheralInfo] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let list = scanner.peripherals.filter { p in
            if onlyNamed && !p.isNamed || onlyConnectable && p.connectable != true { return false }
            return q.isEmpty || matches(p, q)
        }
        guard !places.isEmpty else { return list.sorted(by: comes) }
        return list.sorted { a, b in
            switch (places[a.id], places[b.id]) {
            case (let x?, let y?): x < y
            case (.some, nil): true
            case (nil, .some): false
            // New since the last sort: they wait at the end, in the order they were heard.
            case (nil, nil): a.firstSeen != b.firstSeen ? a.firstSeen < b.firstSeen : a.id.uuidString < b.id.uuidString
            }
        }
    }

    private func matches(_ p: BLEPeripheralInfo, _ q: String) -> Bool {
        let services = p.serviceUUIDs.flatMap { [$0, BLEUUID.serviceName($0)] }
        let maker = p.companyID.flatMap(BLECompany.name)
        return ([p.displayName, p.id.uuidString, maker] + services).compactMap { $0 }.contains { $0.matches(typed: q) }
    }

    private func comes(_ a: BLEPeripheralInfo, before b: BLEPeripheralInfo) -> Bool {
        switch sort {
        case .strongest:
            let x = a.smoothedRSSI ?? Int.min, y = b.smoothedRSSI ?? Int.min
            if x != y { return x > y }
        case .name:
            let order = a.displayName.localizedStandardCompare(b.displayName)
            if order != .orderedSame { return order == .orderedAscending }
        case .newest:
            if a.firstSeen != b.firstSeen { return a.firstSeen > b.firstSeen }
        }
        return a.id.uuidString < b.id.uuidString
    }

    private func settlePlaces() {
        let sorted = scanner.peripherals.sorted(by: comes)
        places = Dictionary(uniqueKeysWithValues: sorted.enumerated().map { ($0.element.id, $0.offset) })
    }

    /// Sorts now, and every few seconds while scanning, so a row stays put long enough to be tapped.
    private func keepPlaces() async {
        settlePlaces()
        var wait = 2
        while scanner.isScanning {
            try? await Task.sleep(for: .seconds(wait))
            if Task.isCancelled { return }
            withAnimation(still ? nil : Motion.settle) { settlePlaces() }
            wait = 8
        }
    }

    // MARK: Below the list

    private var samples: some View {
        Slab(note: scanner.demoMode ? "Demo values are made up. They are labelled Demo everywhere and are never saved as real readings." : nil) {
            Toggle(isOn: Binding(get: { scanner.demoMode }, set: { scanner.setDemo($0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Demo mode").typeStyle(.body).foregroundStyle(t.ink)
                    Text("5 sample devices. Nothing is scanned.").typeStyle(.sub).foregroundStyle(t.ink2)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if !blocked {
                DisclosureGroup("Company IDs Assay can name") {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(BLECompany.table, id: \.id) { ValueRow($0.name, BLECompany.hex($0.id), mono: true) }
                        NoteText("Only these six are built in. Any other company ID is shown as Unknown rather than guessed.")
                    }
                }
            }
        }
    }

    private var limits: some View {
        NoteText("Scans only run while this screen is open. Leaving the screen or the app stops them, and background scanning is not supported in this version. Scanning uses noticeably more battery, so stop when you are done.\n\nSignal strength (RSSI) is a rough guide to distance, not a measurement.\n\nAssay does not track people or places. Nothing is uploaded, and nothing is kept except the UUIDs you pin on this phone. Touch and hold a device to pin it.")
    }

    /// CI only: opens a sample device or the log, which no launch route reaches.
    private func showPreview() async {
        guard ["ble-device", "ble-connected", "ble-write", "ble-sent", "ble-log"].contains(where: AssayPreviewArguments.state) else { return }
        try? await Task.sleep(for: .milliseconds(700))
        if !AssayPreviewArguments.state("ble-log") {
            preview = scanner.peripherals.first { $0.serviceUUIDs.contains("180D") }?.id
        } else {
            for p in scanner.peripherals.filter({ $0.connectable == true }).sorted(by: { ($0.rssi ?? -.infinity) > ($1.rssi ?? -.infinity) }).prefix(2) {
                scanner.connect(p.id)
                for c in scanner.services.flatMap(\.characteristics) where c.properties.read { scanner.read(c.id) }
            }
            scanner.disconnect()
            export = BLELogCopy(scanner)
        }
    }
}

// MARK: - One device in the list

private struct BLEDeviceRow: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let device: BLEPeripheralInfo, stale: TimeInterval?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if typeSize >= .xxLarge {
                name
                signal
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    name
                    Spacer(minLength: 0)
                    signal
                    Chevron()
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if device.isDemo { DemoStamp() }
                if device.guess != nil { EvidenceMark(kind: .inferred) }
                // On one line if it fits. Otherwise what it is stands above whether it connects.
                ViewThatFits(in: .horizontal) {
                    Text("\(what) · \(link)").lineLimit(1)
                    VStack(alignment: .leading, spacing: 1) { Text(what); Text(link.prefix(1).uppercased() + link.dropFirst()) }
                }
                .typeStyle(.sub).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(t.ink2)
            if let dbm = device.smoothedRSSI { BLESignalBar(dbm: dbm, stale: stale != nil).padding(.top, 2) }
        }
        .accessibilityElement(children: .combine)
    }

    private var name: some View {
        Group {
            if device.isNamed {
                Text(device.displayName).fontWeight(.semibold).foregroundStyle(t.ink)
            } else {
                // The end of its identifier tells one unnamed device from the next.
                Text("Unnamed \(Text("…" + device.id.uuidString.suffix(4)).font(t.font(.mono)))").foregroundStyle(t.ink)
                    .accessibilityLabel("Unnamed, identifier ending \(device.id.uuidString.suffix(4).map(String.init).joined(separator: " "))")
            }
        }
        .typeStyle(.body).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var signal: some View {
        if let dbm = device.smoothedRSSI {
            VStack(alignment: typeSize >= .xxLarge ? .leading : .trailing, spacing: 0) {
                Text("\(BLEScale.text(dbm)) dBm").typeStyle(.body).monospacedDigit().foregroundStyle(stale == nil ? t.ink : t.ink2)
                    .accessibilityLabel(BLEScale.spoken(dbm))
                if let stale { Text(BLEScale.ago(stale)).typeStyle(.note).monospacedDigit().foregroundStyle(t.ink2) }
            }
            .fixedSize()
        } else {
            Text("No reading").typeStyle(.sub).foregroundStyle(t.ink2).fixedSize()
        }
    }

    private var link: String { device.connectable.map { $0 ? "connectable" : "not connectable" } ?? "connectable: unknown" }
    private var what: String {
        if let guess = device.guess { return "\(guess.label), inferred" }
        if let id = device.companyID { return BLECompany.name(id) ?? "Unknown maker" }
        if let s = device.serviceUUIDs.first { return BLEUUID.serviceName(s) ?? "Service \(BLEUUID.display(s))" }
        return "No details advertised"
    }
}

// MARK: - Session log

/// The log as it stood when Export was tapped. Scanning carries on behind the sheet.
struct BLELogCopy: Identifiable {
    let id = UUID()
    let text: String
    let events: [BLEEvent]
    let names: [UUID: String]
    let started: Date
    let demo: Bool

    @MainActor init(_ scanner: BLEScanner) {
        text = scanner.sessionLog()
        events = scanner.events
        names = Dictionary(scanner.peripherals.map { ($0.id, $0.displayName) }, uniquingKeysWith: { a, _ in a })
        started = scanner.sessionStart
        demo = scanner.demoMode && scanner.events.allSatisfy(\.isDemo)
    }
}

struct BLELogSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var t
    let log: BLELogCopy
    private static let shown = 80

    private var second: String {
        let count = log.events.count == 1 ? "1 event" : "\(log.events.count) events"
        return "\(count) since \(log.started.formatted(date: .omitted, time: .shortened))."
    }

    var body: some View {
        SheetPage {
            Page("Session log", second: second) {
                Slab("What happened", note: log.events.count > Self.shown ? "The latest \(Self.shown) are listed. The shared text has all \(log.events.count)." : nil, demo: log.demo) {
                    if log.events.isEmpty { Text("None.").typeStyle(.body).foregroundStyle(t.ink2) }
                    ForEach(log.events.suffix(Self.shown).reversed()) { event($0) }
                }
                Slab("What you share", note: "Holds the name, ID and broadcast data of every device in the list, what you read and what you wrote. iOS makes the IDs up for this phone, so they mean nothing on another.", demo: log.demo) {
                    DisclosureGroup("Read the exact text") {
                        // Lines keep their indentation and run off to the right instead of wrapping.
                        ScrollView(.horizontal) {
                            Text(log.text).typeStyle(.monoSmall).foregroundStyle(t.ink).textSelection(.enabled).fixedSize()
                        }
                    }
                }
            }
            .pinned {
                ShareLink(item: log.text, subject: Text("Assay Bluetooth session log")) { Text("Share the log") }.buttonStyle(PrimaryButtonStyle())
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func event(_ e: BLEEvent) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(e.date, format: .dateTime.hour().minute().second()).typeStyle(.monoSmall)
                if let id = e.deviceID { Text(log.names[id] ?? "Device ending \(String(id.uuidString.suffix(4)))").typeStyle(.note) }
                if e.isDemo && !log.demo { DemoStamp() }
            }
            .foregroundStyle(t.ink2)
            Text(e.message).typeStyle(.sub).foregroundStyle(t.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
