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
