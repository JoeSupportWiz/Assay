import SwiftUI

// MARK: - One device

struct BLEDeviceView: View {
    @Environment(\.theme) private var t
    @Environment(\.accessibilityReduceMotion) private var still
    let scanner: BLEScanner
    let deviceID: UUID
    @State private var writeTarget: BLECharacteristicInfo?

    private var device: BLEPeripheralInfo? { scanner.peripheral(deviceID) }
    /// What is true about the link to this device. A failed or dropped link is not a connection.
    private var link: BLEConnectionState { scanner.connectedID == deviceID ? scanner.connection : .idle }
    private var mine: [BLEReading] { scanner.readings.filter { $0.deviceID == deviceID } }

    var body: some View {
        ScrollViewReader { proxy in
            Page(device?.displayName ?? "Bluetooth device", second: second, hue: .sky) {
                if let d = device {
                    // Once a connection has been asked for, its outcome is what the page is about.
                    if link != .idle { connection(d).id("link") }
                    TimelineView(.periodic(from: .now, by: 5)) { time in
                        VStack(alignment: .leading, spacing: 10) {
                            BLESignalCard(device: d, now: time.date, scanning: scanner.isScanning)
                            NoteText("Smoothed to reduce jumping. Walls, bodies and the phone’s orientation change RSSI a lot, so treat it as a rough guide.")
                        }
                    }
                    if !link.isOpen, scanner.services.isEmpty, !mine.isEmpty { earlier(d) }
                    if link == .idle { offer(d) }
                    guess(d)
                    advert(d)
                } else {
                    EmptyPlate("Not heard recently", detail: "Assay has heard nothing from this device lately. It may still be there. Go back and scan again.")
                }
                identifier
            }
            .onChange(of: link.isOpen) { _, begun in
                if begun { withAnimation(still ? nil : Motion.settle) { proxy.scrollTo("link", anchor: .top) } }
            }
            .onChange(of: link) { _, now in
                if now == .ready, !scanner.services.isEmpty { AccessibilityNotification.Announcement("Connected. \(scanner.services.count.of("service")).").post() }
            }
        }
        .pinned { if let d = device { action(d) } }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { scanner.togglePin(deviceID) } label: {
                    Label(scanner.isPinned(deviceID) ? "Unpin" : "Pin", systemImage: scanner.isPinned(deviceID) ? "pin.fill" : "pin")
                }
            }
        }
        .sheet(item: $writeTarget) { c in
            BLEWriteSheet(scanner: scanner, characteristic: c, device: device?.displayName ?? "Unnamed").environment(\.theme, t)
        }
        .onAppear { scanner.detailAppeared(deviceID); showPreview() }
        .onDisappear { scanner.detailDisappeared(deviceID) }
    }

    private var second: String {
        guard let d = device else { return "Not heard recently." }
        return d.guess.map { "\($0.label), inferred." } ?? "It has not said what it is."
    }

    // MARK: Connect

    /// Why connecting can't work right now, or nil.
    private func obstacle(_ d: BLEPeripheralInfo) -> String? {
        if d.connectable == false { return "This device says it is not connectable." }
        if d.isDemo { return nil }
        switch scanner.authState {
        case .off: return "Bluetooth is off."
        case .unauthorized, .unsupported, .resetting: return "Bluetooth is not available."
        case .poweredOn, .notStarted, .unknown: return nil
        }
    }

    @ViewBuilder private func action(_ d: BLEPeripheralInfo) -> some View {
        switch link {
        case .connecting, .discovering:
            Button("Cancel connecting") { scanner.disconnect() }.buttonStyle(SecondaryButtonStyle())
        case .ready:
            Button("Disconnect") { withAnimation(still ? nil : Motion.settle) { scanner.disconnect() } }.buttonStyle(SecondaryButtonStyle())
        case .idle, .failed, .disconnected:
            let obstacle = obstacle(d)
            if let obstacle { Text(obstacle).typeStyle(.sub).foregroundStyle(t.ink2).multilineTextAlignment(.center) }
            Button(link == .idle ? "Connect and read services" : "Connect again") {
                withAnimation(still ? nil : Motion.settle) { scanner.connect(deviceID) }
            }
            .buttonStyle(PrimaryButtonStyle()).disabled(obstacle != nil)
        }
    }

    @ViewBuilder private func offer(_ d: BLEPeripheralInfo) -> some View {
        if d.connectable == false {
            EmptyPlate("Services", second: "Can’t be read.", detail: "The device says it takes no connections, so its advert is all there is.")
        } else {
            EmptyPlate("Services", second: "Not read yet.", detail: (d.connectable == nil ? "This device has not said whether it accepts connections. " : "")
                + "Connecting is optional and only happens when you tap the button below. The connection closes when you leave this screen.")
        }
    }

    // MARK: Services

    @ViewBuilder private func connection(_ d: BLEPeripheralInfo) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle("Services")
                switch link {
                case .idle: EmptyView()
                case .connecting: Slab { WorkingRow("Connecting…") }
                case .discovering: Slab { WorkingRow("Discovering services…") }
                case .ready:
                    if scanner.services.isEmpty { Slab { Notice(.info, "Connected", detail: "The device lists no services.").outcome() } }
                    else { NoteText((d.isDemo ? "Sample services; no real connection was made. " : "Connected. ") + "Reading is safe: it only asks the device for a value. Writing is separate and always asks first.") }
                case .failed(let why): Slab { Notice(.problem, "Not connected", detail: why).outcome() }
                case .disconnected(let why):
                    Slab { Notice(.caution, "Disconnected", detail: [why, scanner.services.isEmpty ? nil : "What was read is still below."].compactMap { $0 }.joined(separator: " ")).outcome() }
                }
            }
            ForEach(scanner.services) { service($0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func service(_ s: BLEServiceInfo) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(s.name ?? "Unknown service").typeStyle(.headline).foregroundStyle(t.ink)
                    if s.isDemo { DemoStamp() }
                }
                Text(BLEUUID.display(s.uuid)).typeStyle(.monoSmall).foregroundStyle(t.ink2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            Slab {
                if s.characteristics.isEmpty {
                    Text(link == .discovering ? "Asking what it holds…" : "Nothing listed.").typeStyle(.sub).foregroundStyle(t.ink2)
                }
                ForEach(s.characteristics) { c in
                    BLECharacteristicRow(info: c, history: scanner.readings(for: c.id), error: scanner.readErrors[c.id], write: scanner.writes[c.id],
                                         live: link == .ready, read: { scanner.read(c.id) }, compose: { writeTarget = c })
                }
            }
        }
    }

    /// Values outlive the connection, so they stay in reach after disconnecting.
    private func earlier(_ d: BLEPeripheralInfo) -> some View {
        var seen = Set<String>()
        let latest = mine.filter { seen.insert($0.charID).inserted }
        return Slab("Read this session", demo: d.isDemo) {
            ForEach(latest) { r in
                VStack(alignment: .leading, spacing: 2) {
                    Text(BLEUUID.characteristicName(r.charUUID) ?? "Unknown \(BLEUUID.display(r.charUUID))").typeStyle(.sub).foregroundStyle(t.ink2)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(r.answer).typeStyle(.body).foregroundStyle(t.ink).textSelection(.enabled)
                        Spacer(minLength: 0)
                        Text(r.date, format: .dateTime.hour().minute().second()).typeStyle(.monoSmall).foregroundStyle(t.ink2)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: What it broadcasts

    private func guess(_ d: BLEPeripheralInfo) -> some View {
        Slab("What it might be", note: d.guess == nil ? "Nothing in the advert is specific enough to guess from."
             : "Based only on the advertised service UUIDs and company ID. The device has not said what it is.", demo: d.isDemo) {
            VStack(alignment: .leading, spacing: 3) {
                Text(d.guess?.label ?? "No guess").typeStyle(.headline).foregroundStyle(t.ink).fixedSize(horizontal: false, vertical: true)
                if let sure = d.guess?.confidence { Tag(style: .inferred(sure), colour: t.ink2) }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private struct Line { let fact: Fact; var mono = false }

    private func advert(_ d: BLEPeripheralInfo) -> some View {
        let lines = lines(d)
        return VStack(alignment: .leading, spacing: 10) {
            Slab("What it broadcasts", demo: d.isDemo) {
                ForEach(lines, id: \.fact.label) { line in
                    // Sample values are made up, so none of them carries an evidence mark.
                    ValueRow(line.fact.label, line.fact.value, evidence: d.isDemo ? nil : line.fact.evidence, mono: line.mono)
                }
            }
            if !d.isDemo { EvidenceKey(facts: lines.map(\.fact)) }
        }
    }

    private func lines(_ d: BLEPeripheralInfo) -> [Line] {
        func line(_ label: String, _ value: String?, missing: String = "Not advertised", mono: Bool = false) -> Line {
            Line(fact: Fact(label: label, value: value ?? missing, evidence: value == nil ? .unknown : .observed), mono: mono && value != nil)
        }
        var out = [line("Name", d.isNamed ? d.displayName : nil),
                   line("Connectable", d.connectable.map { $0 ? "Yes" : "No" }),
                   line("Tx power", d.txPower.map { "\(BLEScale.text($0)) dBm" })]
        if d.serviceUUIDs.isEmpty { out.append(line("Services", nil, missing: "None advertised")) }
        for s in d.serviceUUIDs { out.append(line("Service \(BLEUUID.display(s))", BLEUUID.serviceName(s), missing: "Unknown")) }
        if let id = d.companyID { out.append(line("Company \(BLECompany.hex(id))", BLECompany.name(id), missing: "Not in Assay’s list")) }
        out.append(line("Manufacturer data", d.manufacturerData.map(BLEHex.string), missing: "None advertised", mono: true))
        return out
    }

    private var identifier: some View {
        Slab(note: "This UUID is assigned by iOS and is only meaningful on this phone.") {
            VStack(alignment: .leading, spacing: 3) {
                Text("Peripheral UUID").typeStyle(.body).foregroundStyle(t.ink)
                Text(deviceID.uuidString).typeStyle(.monoSmall).foregroundStyle(t.ink2).textSelection(.enabled)
            }
            .fixedSize(horizontal: false, vertical: true)
            if let d = device, !d.isDemo { LabeledContent("Last heard") { Text(d.lastSeen, format: .dateTime.hour().minute().second()).monospacedDigit() } }
        }
    }

    /// CI only: the same taps a person would make on a sample device.
    private func showPreview() {
        guard BLEDemo.isDemoID(deviceID), link == .idle, ["ble-connected", "ble-write", "ble-sent"].contains(where: AssayPreviewArguments.state) else { return }
        scanner.connect(deviceID)
        let all = scanner.services.flatMap(\.characteristics)
        for c in all where c.properties.read { scanner.read(c.id) }
        guard !AssayPreviewArguments.state("ble-connected") else { return }
        Task {
            // A sheet can't open while its page is still sliding in.
            try? await Task.sleep(for: .milliseconds(700))
            writeTarget = all.first { $0.properties.canWrite }
        }
    }
}

extension BLEReading {
    /// The most useful form of the value: what it means, then its text, then its bytes.
    var answer: String { meaning ?? text.map { "“\($0)”" } ?? hex }
}

// MARK: - One characteristic

/// What it can do, its two actions, and under them what came back.
private struct BLECharacteristicRow: View {
    @Environment(\.theme) private var t
    @Environment(\.dynamicTypeSize) private var typeSize
    let info: BLECharacteristicInfo, history: [BLEReading], error: String?, write: BLEWrite?, live: Bool
    let read: () -> Void, compose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if typeSize >= .xxLarge {
                name
                if live { buttons }
            } else {
                HStack(alignment: .top, spacing: 10) { name; Spacer(minLength: 0); if live { buttons } }
            }
            if let error { Notice(.problem, "Not read", detail: error).outcome() }
            if let latest = history.first { value(latest) }
            if let write { BLEWriteOutcome(write: write) }
            if !history.isEmpty || !info.descriptors.isEmpty { details }
        }
        .onChange(of: history.first?.date) { _, now in
            if now != nil, let latest = history.first { AccessibilityNotification.Announcement("\(info.name ?? "Value"): \(latest.answer)").post() }
        }
    }

    private var name: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(info.name ?? "Unknown").typeStyle(.body).fontWeight(.medium).foregroundStyle(t.ink)
            Text(BLEUUID.display(info.uuid)).typeStyle(.monoSmall).foregroundStyle(t.ink2)
            Text(info.properties.labels.isEmpty ? "No properties listed" : info.properties.labels.joined(separator: " · ")).typeStyle(.note).foregroundStyle(t.ink2)
            if info.properties.notify || info.properties.indicate {
                Text("Notifications are not subscribed in this version.").typeStyle(.note).foregroundStyle(t.ink2)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            if info.properties.read { Button("Read", action: read).accessibilityLabel("Read \(info.name ?? "value")") }
            if info.properties.canWrite { Button("Write…", action: compose).accessibilityLabel("Write to \(info.name ?? "this characteristic")") }
        }
        .buttonStyle(SmallButtonStyle()).fixedSize()
    }

    private func value(_ r: BLEReading) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if r.answer != r.hex { Text(r.answer).typeStyle(.headline).foregroundStyle(t.ink).textSelection(.enabled) }
                else { Text(r.hex).typeStyle(.mono).fontWeight(.semibold).foregroundStyle(t.ink).textSelection(.enabled) }
                Spacer(minLength: 0)
                Text(r.date, format: .dateTime.hour().minute().second()).typeStyle(.monoSmall).foregroundStyle(t.ink2)
            }
            if r.answer != r.hex { Text(r.hex).typeStyle(.monoSmall).foregroundStyle(t.ink2).textSelection(.enabled) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var details: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 12) {
                if let r = history.first {
                    ValueRow("Hex", r.hex, mono: true)
                    ValueRow("Text", r.text.map { "“\($0)”" } ?? "Not text")
                    ValueRow("Number", r.number ?? "Not 1, 2, 4 or 8 bytes")
                    if r.number != nil { NoteText("The number is read little-endian and unsigned.") }
                }
                ForEach(info.descriptors) { d in ValueRow("Descriptor \(BLEUUID.display(d.uuid))", d.name ?? "Unknown") }
                if history.count > 1 {
                    Text("Earlier values").typeStyle(.sub).fontWeight(.semibold).foregroundStyle(t.ink).accessibilityAddTraits(.isHeader)
                    ForEach(history.dropFirst()) { r in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(r.date, format: .dateTime.hour().minute().second()).foregroundStyle(t.ink2)
                            Text(r.hex).foregroundStyle(t.ink).textSelection(.enabled)
                        }
                        .typeStyle(.monoSmall).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        } label: {
            Text(history.count > 1 ? "Details and \(history.count - 1) earlier" : "Details").typeStyle(.sub).foregroundStyle(t.ink2)
        }
    }
}

/// How a write really went. Only the device's own answer counts as confirmed.
struct BLEWriteOutcome: View {
    let write: BLEWrite
    /// True where the write was sent from, which is where its answer is read out.
    var fresh = false
    private var bytes: String { "\(write.data.count) byte\(write.data.count == 1 ? "" : "s")" }
    private var answer: Notice? {
        switch write.outcome {
        case .waiting: nil
        case .confirmed: Notice(.success, "Confirmed", detail: "The device acknowledged \(bytes). That says they arrived, not what they did.")
        case .unconfirmed: Notice(.info, "Sent without confirmation", detail: "\(bytes) went out. The device does not answer this kind of write.")
        case .unanswered: Notice(.caution, "No answer", detail: "\(bytes) went out, but the link closed before the device confirmed.")
        case .refused(let why): Notice(.problem, "Not written", detail: why)
        case .demo: Notice(.info, "Nothing was sent", detail: "This is a demo device. Its sample value now holds \(bytes).")
        }
    }
    var body: some View {
        if let answer { if fresh { answer.outcome() } else { answer } } else { WorkingRow("Sent. Waiting for the device to confirm…") }
    }
}

// MARK: - Write sheet (the only place a write can start)

struct BLEWriteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var t
    let scanner: BLEScanner
    let characteristic: BLECharacteristicInfo
    let device: String

    @State private var format: BLEWriteFormat = .hex
    @State private var width: BLEWriteWidth = .one
    @State private var input = ""
    @State private var confirmed = false
    @State private var sent = false
    @FocusState private var typing: Bool

    private var result: Result<Data, BLEInputError> { BLEWritePayload.bytes(format: format, input: input, width: width) }
    private var bytes: Data? { if case .success(let d) = result { return d } else { return nil } }
    private var writable: Bool { characteristic.properties.canWrite }
    private var linked: Bool { scanner.connection == .ready }
    private var waiting: Bool { scanner.writes[characteristic.id]?.outcome == .waiting }
    private var canSend: Bool { writable && confirmed && bytes != nil && !sent && linked && !waiting }

    var body: some View {
        SheetPage {
            Page("Write to \(device)", second: "\(characteristic.name ?? "Unknown characteristic").") {
                Slab {
                    Notice(.caution, "Writing changes something on the other device", detail: "Assay cannot tell what a value does. Only write values you understand.")
                    if characteristic.isDemo { HStack(spacing: 8) { Text("Demo device: nothing is sent").typeStyle(.body).foregroundStyle(t.ink); DemoStamp() } }
                    if !writable { Text("This characteristic does not support writing, so the controls are switched off.").typeStyle(.body).foregroundStyle(t.ink) }
                }
                value
                VStack(alignment: .leading, spacing: 14) {
                    outgoing
                    Slab { Toggle("I understand and want to send these bytes", isOn: $confirmed).disabled(!writable || bytes == nil || sent) }
                }
                Slab("Where it goes") {
                    ValueRow("Characteristic", BLEUUID.display(characteristic.uuid), mono: true)
                    ValueRow("Method", characteristic.properties.write ? "Write with response" : characteristic.properties.writeNoResponse ? "Write without response" : "Not supported")
                }
            }
            .pinned { action }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(sent ? "Done" : "Cancel") { dismiss() } } }
        }
        .onChange(of: input) { _, _ in confirmed = false; sent = false }
        .onChange(of: format) { _, _ in confirmed = false; sent = false }
        .onChange(of: width) { _, _ in confirmed = false; sent = false }
        .onChange(of: scanner.writes[characteristic.id]?.outcome) { old, new in if sent, old == .waiting { feel(new) } }
        .task { await showPreview() }
    }

    // MARK: Parts

    private var value: some View {
        Slab("Value") {
            Picker("Format", selection: $format) { ForEach(BLEWriteFormat.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            FieldRow(format == .hex ? "Bytes in hex" : format == .text ? "Text, sent as UTF-8" : "Whole number, sent little-endian") {
                TextField(placeholder, text: $input, prompt: Text(placeholder).foregroundStyle(t.ink2))
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .keyboardType(format == .number ? .numbersAndPunctuation : .default)
                    .font(t.font(.mono)).focused($typing).frame(minHeight: 30)
            }
            if format == .number {
                PickerRow("Size", selection: $width) { ForEach(BLEWriteWidth.allCases) { Text($0.label).tag($0) } }
            }
        }
        .disabled(!writable)
    }

    /// The point of the sheet: exactly what leaves the phone.
    private var outgoing: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(sent ? "Bytes in this write" : "Bytes that will be sent").typeStyle(.sub).foregroundStyle(t.heroInk2).accessibilityAddTraits(.isHeader)
            switch result {
            case .success(let d):
                Text(BLEHex.string(d)).font(d.count <= 16 ? Font.system(.title2, design: .monospaced).weight(.semibold) : t.font(.mono))
                    .foregroundStyle(t.heroInk).textSelection(.enabled)
                Text("\(d.count) byte\(d.count == 1 ? "" : "s"). \(confirmation)").typeStyle(.sub).monospacedDigit().foregroundStyle(t.heroInk2)
            case .failure(let problem):
                Text(input.isEmpty ? "Nothing to send yet." : problem.text).typeStyle(.headline).foregroundStyle(t.heroInk)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .featureSurface()
    }

    private var confirmation: String {
        if characteristic.isDemo { return "They stay on this phone." }
        return characteristic.properties.write ? "The device answers whether it accepted them." : "The device does not confirm this kind of write."
    }

    @ViewBuilder private var action: some View {
        if sent, let write = scanner.writes[characteristic.id] {
            VStack(alignment: .leading, spacing: 6) {
                BLEWriteOutcome(write: write, fresh: true)
                if write.outcome != .waiting { Text("Change the value to write again.").typeStyle(.note).foregroundStyle(t.ink2).padding(.leading, 38) }
            }
            .padding(.horizontal, Metrics.rowH).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading).slabSurface()
        } else if writable {
            if let hint { Text(hint).typeStyle(.sub).foregroundStyle(t.ink2).multilineTextAlignment(.center) }
            Button(bytes.map { "Send \($0.count) byte\($0.count == 1 ? "" : "s")" } ?? "Send") { send() }
                .buttonStyle(PrimaryButtonStyle()).disabled(!canSend)
        }
    }

    private var hint: String? {
        if !linked { return "The link is closed. Connect again to write." }
        if waiting { return "Waiting for the last write to be confirmed." }
        if bytes == nil { return "Enter a value first." }
        return confirmed ? nil : "Turn on the switch above to send."
    }

    private var placeholder: String {
        switch format { case .text: "Text"; case .hex: "01 FF 2A"; case .number: "42" }
    }

    // MARK: Sending

    private func send() {
        guard canSend, let d = bytes else { return }
        typing = false
        scanner.write(characteristic.id, data: d)
        withAnimation(Motion.settle) { sent = true }
        confirmed = false
        feel(scanner.writes[characteristic.id]?.outcome)
    }

    private func feel(_ outcome: BLEWrite.Outcome?) {
        switch outcome {
        case .confirmed: Haptics.success()
        case .refused: Haptics.error()
        case .unanswered: Haptics.warning()
        case .unconfirmed, .demo: Haptics.selection()
        case .waiting, nil: break
        }
    }

    /// CI only: fills the sheet in, and for one picture sends to the demo device.
    private func showPreview() async {
        guard characteristic.isDemo, AssayPreviewArguments.state("ble-write") || AssayPreviewArguments.state("ble-sent") else { return }
        input = "01 FF 2A"
        // Changing the value clears the switch, so it goes on afterwards.
        try? await Task.sleep(for: .milliseconds(300))
        confirmed = true
        if AssayPreviewArguments.state("ble-sent") { try? await Task.sleep(for: .milliseconds(100)); send() }
    }
}
