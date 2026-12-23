import Foundation

/// The last device check, in the form the drawing needs. A fact that wasn't read stays nil and is drawn dashed or not at all.
struct DeviceReading: Equatable {
    /// What sits at the top of the screen.
    enum Top: Equatable {
        case island, notch, home
        /// Reads an identifier such as "iPhone17,1". New phones are assumed to have a Dynamic Island.
        init(model: String) {
            let numbers = model.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
            guard model.hasPrefix("iPhone"), numbers.count >= 2 else { self = .island; return }
            switch (numbers[0], numbers[1]) {
            case (12, 8), (14, 6): self = .home
            case (...14, _), (17, 5): self = .notch
            default: self = .island
            }
        }
    }
    var top = Top.island
    var system: String?
    var build: String?
    var storage: String?
    var battery: Int?
    /// The check asked for the battery and iOS didn't answer.
    var batteryHidden = false
    var charging = false
    var lowPower: Bool?
    /// 0 nominal to 3 critical.
    var thermal: Int?
    var uptimeDays: Double?
    /// A status-bar override, and whether Assay read it or worked it out.
    var override: Evidence?

    init() {}
    init(_ facts: [Fact]) {
        for fact in facts where fact.evidence != .unknown || fact.label == "Battery" {
            let value = fact.value
            switch fact.label {
            case "Model": top = Top(model: value)
            case "iOS":
                let parts = value.split(separator: " ")
                system = parts.first.map(String.init)
                build = parts.dropFirst().first.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "()")) }
            case "Battery":
                if value.hasSuffix("%"), let level = Int(value.dropLast()) { battery = min(max(level, 0), 100) } else { batteryHidden = true }
            case "Charging state": charging = value == "Charging" || value == "Full"
            case "Low Power Mode": lowPower = value == "On"
            case "Thermal state": thermal = ["Nominal", "Fair", "Serious", "Critical"].firstIndex(of: value)
            case "Free storage": storage = value.split(whereSeparator: \.isWhitespace).first.map(String.init)
            case "Uptime": uptimeDays = Self.days(value)
            case "Status bar override": if value == "Present" { override = fact.evidence }
            default: break
            }
        }
    }

    /// Reads "3d 4h 12m" as days. Other languages use other letters; then the drawing leaves the cells out.
    private static func days(_ text: String) -> Double? {
        var total = 0.0, number = "", found = false
        for character in text {
            if character.isNumber { number.append(character); continue }
            guard let value = Double(number) else { continue }
            switch character {
            case "d": total += value; found = true
            case "h": total += value / 24; found = true
            case "m": total += value / 1440; found = true
            default: continue
            }
            number = ""
        }
        return found ? total : nil
    }
}
