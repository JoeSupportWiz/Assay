import SwiftUI

/// The same helper as the one distributed with this build. It is shared only when the owner taps.
struct MacBackupToolsView: View {
    @Environment(\.theme) private var t
    @State private var finished = false
    private let zip = Bundle.main.url(forResource: "Assay-USB-Backup-Mac", withExtension: "zip")

    var body: some View {
        Page("Mac helper", second: zip == nil ? "Missing from this build." : "One small folder. Your Mac needs it once.", hue: .peach, art: .folder) {
            VStack(alignment: .leading, spacing: 9) {
                folder
                NoteText("Only the launcher, two scripts and instructions. Sending it does not start a backup.")
            }
            Slab("Then, on your Mac") {
                MacStep(1, "Unzip it", "AirDrop puts it in Downloads.")
                MacStep(2, "Check it has what it needs", "Python 3 and libimobiledevice. The README lists the prerequisites. Nothing is installed for you.")
                MacStep(3, "Connect this iPhone by USB", "Approve Trust if prompted.")
                MacStep(4, "Open Assay USB Backup.command", "Choose the request and confirm the backup there. The backup stays on the Mac; send only the result JSON back to Assay.")
            }
            Slab { Button { finished = true } label: { RowLabel("Back to the backup request", glyph: .symbol("externaldrive")) } }
        }
        .pinned {
            if let zip {
                ShareLink(item: zip) { Text("Send to your Mac") }.buttonStyle(PrimaryButtonStyle())
                    .accessibilityHint("AirDrop the ZIP, or save it to Files.")
            } else {
                Text("The helper is missing from this build.").typeStyle(.sub).foregroundStyle(t.ink2)
            }
        }
        .leaves(when: finished)
    }

    /// What arrives on the Mac, with the one file to open picked out.
    private var folder: some View {
        Slab {
            file("Assay USB Backup.command", "Open this one", "terminal", open: true)
            file("README.md", "What it needs, and what the result means", "doc.text")
            file("assay_handoff.py", nil, "curlybraces")
            file("assay_usb_backup.py", nil, "curlybraces")
        }
    }
    private func file(_ name: String, _ detail: String?, _ symbol: String, open: Bool = false) -> some View {
        HStack(spacing: Metrics.gap) {
            GlyphView(.symbol(symbol))
            VStack(alignment: .leading, spacing: 2) {
                Text(name).typeStyle(.mono).fontWeight(open ? .semibold : .regular)
                if let detail { Text(detail).typeStyle(.sub).foregroundStyle(open ? t.accentInk.opacity(0.75) : t.ink2) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(open ? t.accentInk : t.ink)
        .padding(.horizontal, open ? Metrics.rowH : 0).padding(.vertical, open ? Metrics.rowV : 0)
        .background { if open { Rectangle().fill(t.accent) } }
        .padding(.horizontal, open ? -Metrics.rowH : 0).padding(.vertical, open ? -Metrics.rowV : 0)
        .accessibilityElement(children: .combine).hairline(from: Metrics.glyphInset)
    }
}
