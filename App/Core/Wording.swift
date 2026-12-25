import Foundation

extension Date {
    /// "Today 10:07", "Yesterday 18:30" or "3 Nov 2026 at 18:30".
    var when: String {
        let time = formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDateInToday(self) { return "Today \(time)" }
        if Calendar.current.isDateInYesterday(self) { return "Yesterday \(time)" }
        return formatted(date: .abbreviated, time: .shortened)
    }
    /// The same, inside a sentence: "today 10:07".
    var whenInline: String { Calendar.current.isDateInToday(self) || Calendar.current.isDateInYesterday(self) ? when.prefix(1).lowercased() + when.dropFirst() : when }
}

extension Int {
    /// "12.4 MB"
    var fileSize: String { ByteCountFormatter.string(fromByteCount: Int64(self), countStyle: .file) }
    /// "1 file", "3 files"
    func of(_ noun: String, _ plural: String? = nil) -> String { self == 1 ? "1 \(noun)" : "\(formatted()) \(plural ?? noun + "s")" }
}

extension String {
    /// With places for a long name to break: after . / - _ @ and before a capital inside a word. Without them iOS adds a hyphen that isn’t part of the name.
    /// Only for showing: whatever can be copied keeps its own characters.
    var breakable: String {
        var out = "", last: Character?
        for c in self {
            if c.isUppercase, last?.isLowercase == true { out.append("\u{200B}") }
            out.append(c)
            if "./-_@".contains(c) { out.append("\u{200B}") }
            last = c
        }
        return out
    }

    /// Whether this has what someone typed in it. An apostrophe counts whichever way their keyboard draws it.
    func matches(typed: String) -> Bool {
        straightened.localizedCaseInsensitiveContains(typed.straightened)
    }
    private var straightened: String { replacingOccurrences(of: "’", with: "'") }
}

extension Result where Failure == Error {
    /// What to say when Files couldn’t open what was picked. nil when it did, and when the person closed it without choosing.
    var refusal: String? {
        guard case .failure(let error) = self, (error as NSError).code != NSUserCancelledError else { return nil }
        return "Files couldn’t open it. Try choosing it again."
    }
}
