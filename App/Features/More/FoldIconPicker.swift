import SwiftUI

/// Launchable alternate app icons, not third-party Home Screen icon packs.
struct FoldIconPicker: View {
    @Environment(\.theme) private var t
    @State private var active: String? = UIApplication.shared.alternateIconName
    @State private var busy = false
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("App icon")
            if UIApplication.shared.supportsAlternateIcons {
                HStack(alignment: .top, spacing: 20) {
                    ForEach(["Default", "Millennium", "Pinstripe"], id: \.self) { choice($0) }
                    Spacer(minLength: 0)
                }
                if failed { Notice(.caution, "iOS didn’t change the icon", detail: "Your previous choice is still in use if shown above.").outcome() }
            } else {
                Text("Alternate icons aren’t available in this installation.").typeStyle(.body).foregroundStyle(t.ink)
            }
            NoteText("Changes only Assay’s icon. Default follows your Home Screen appearance.")
        }
        .onAppear { active = UIApplication.shared.alternateIconName }
    }

    private func choice(_ label: String) -> some View {
        let target: String? = label == "Default" ? nil : "Fold" + label, selected = active == target
        return Button { set(target) } label: {
            VStack(spacing: 9) {
                Image("icon-preview-" + label.lowercased()).resizable().frame(width: 72, height: 72).accessibilityIgnoresInvertColors()
                    .clipShape(RoundedRectangle(cornerRadius: 16.5, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 16.5, style: .continuous).strokeBorder(t.edge(0.12), lineWidth: 1) }
                    .padding(4)
                    .overlay { RoundedRectangle(cornerRadius: 20.5, style: .continuous).strokeBorder(selected ? t.ink : .clear, lineWidth: 2) }
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                    Text(label).typeStyle(.sub).fontWeight(selected ? .semibold : .regular)
                }
                .foregroundStyle(t.ink)
            }
        }
        .buttonStyle(CardButtonStyle()).disabled(busy)
        .accessibilityElement(children: .ignore).accessibilityLabel(label + " icon")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func set(_ name: String?) {
        guard !busy, active != name, UIApplication.shared.supportsAlternateIcons else { return }
        busy = true; failed = false
        UIApplication.shared.setAlternateIconName(name) { error in
            DispatchQueue.main.async { busy = false; active = UIApplication.shared.alternateIconName; failed = error != nil }
        }
    }
}
