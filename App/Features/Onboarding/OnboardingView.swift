import SwiftUI

/// Two steps: what Assay is, shown on this very iPhone, and how it should reach it.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var t
    @State private var path: [Step] = AssayPreviewArguments.state("engine-step") ? [.engine] : []
    @State private var choice: EngineMode = .iphone
    @State private var name = ""
    @State private var facts: [Fact] = []
    @State private var opened = false
    @FocusState private var naming: Bool

    private enum Step: Hashable { case engine }

    var body: some View {
        NavigationStack(path: $path) {
            welcome.navigationDestination(for: Step.self) { _ in engine }
        }
    }

    // MARK: Welcome

    private var welcome: some View {
        Page("Assay", root: true, heading: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    if !t.isHomage {
                        FoldMark().fill(t.ink).frame(width: 17, height: 24).accessibilityHidden(true)
                        Text("Assay").typeStyle(.headline).foregroundStyle(t.ink)
                    }
                    Spacer(minLength: 0)
                    StepCue(1)
                }
                phone
            }
            VStack(alignment: .leading, spacing: 8) {
                PageHeading("This is your iPhone,", second: "opened up.")
                Text("Check your iPhone, edit wallpapers and inspect the apps you sign.")
                    .typeStyle(.body).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Slab {
                FieldRow("Your name, only to greet you on Home") {
                    TextField("Your name", text: $name, prompt: Text("Optional").foregroundStyle(t.ink2))
                        .textContentType(.givenName).autocorrectionDisabled().submitLabel(.done).focused($naming)
                        .accessibilityHint("Only used to greet you on Home.")
                }
            }
        }
        .pinned {
            Button("Continue") {
                model.userName = name.trimmingCharacters(in: .whitespaces)
                naming = false
                path = [.engine]
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .task {
            // The same public facts Lab shows, read here and sent nowhere.
            facts = LocalFacts.collect()
            try? await Task.sleep(for: .milliseconds(250))
            opened = true
            if AssayPreviewArguments.state("onboard-walk") { walk() }
        }
    }

    private var phone: some View {
        VStack(alignment: .leading, spacing: 6) {
            DeviceFigure(facts: facts, open: opened)
            VStack(alignment: .leading, spacing: 1) {
                Text("Read on this iPhone just now").typeStyle(.headline).foregroundStyle(t.heroInk)
                Text("Nothing was sent and nothing was changed.").typeStyle(.note).foregroundStyle(t.heroInk2)
            }
            .fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
            .padding(.leading, 14)
        }
        .padding(.leading, 6).padding(.trailing, 14).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .featureSurface()
    }

    // MARK: Engine

    private var engine: some View {
        Page("Engine", heading: false) {
            VStack(alignment: .leading, spacing: 8) {
                StepCue(2)
                PageHeading("How should Assay reach your iPhone?", role: .title)
                Text("You can change this later in More › Engine.").typeStyle(.body).foregroundStyle(t.ink2).fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: Metrics.gap) {
                option(.iphone, "iPhone only", "Check the clock, inspect logs, or save a corrected copy of a display preset.", hue: .sky)
                option(.mac, "Mac companion", "Hand off a standard USB backup to your Mac and import its result.", hue: .peach)
                NoteText("Neither can change system settings. The demo device can, so you can practise reviewing and undoing a change.")
            }
        }
        .pinned {
            Button("Get started") { finish(choice) }.buttonStyle(PrimaryButtonStyle())
            Button("Explore with a demo device") { finish(.demo) }.buttonStyle(SecondaryButtonStyle())
        }
    }

    private func option(_ mode: EngineMode, _ title: String, _ detail: String, hue: ModuleHue) -> some View {
        let selected = choice == mode, shape = RoundedRectangle(cornerRadius: t.tileRadius, style: .continuous)
        return Button { choice = mode; Haptics.selection() } label: {
            HStack(alignment: .center, spacing: 14) {
                EngineArt(mode: mode, hue: hue).frame(width: 92, height: 104)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).typeStyle(.headline).foregroundStyle(t.tileInk)
                    Text(detail).typeStyle(.sub).foregroundStyle(t.tileInk2)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                ChoiceMark(selected: selected)
            }
            .padding(16)
            .tileSurface(hue)
            .overlay { shape.strokeBorder(selected ? t.tileInk : .clear, lineWidth: 2) }
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .combine).accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func finish(_ mode: EngineMode) {
        model.engineMode = mode
        withAnimation(Motion.settle) { model.hasOnboarded = true }
        Task { await model.refresh() }
    }
    /// CI only: both steps and on to Home, to be filmed.
    private func walk() {
        Task {
            try? await Task.sleep(for: .seconds(4)); path = [.engine]
            try? await Task.sleep(for: .seconds(4)); finish(.demo)
        }
    }
}

private struct StepCue: View {
    @Environment(\.theme) private var t
    let step: Int
    init(_ step: Int) { self.step = step }
    var body: some View { Text("Step \(step) of 2").typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit() }
}
