import SwiftUI
import UniformTypeIdentifiers

/// The pictures inside a wallpaper file: look at each one, put another in its place, save a new copy.
/// The file never says which picture sits in front, so neither does this screen.
@MainActor struct CanvasRootView: View {
    /// What was being done when something went wrong, so the message is about that.
    private enum Job { case open, look, replace, export }

    @Environment(\.theme) private var t
    @State private var project: URL?
    @State private var index: CanvasIndex?
    /// New for every file opened, even the same one twice, so no thumbnail outlives its file.
    @State private var opened = UUID()
    /// For pictures that share a file name: the folder that tells them apart.
    @State private var folders: [String: String] = [:]
    @ScaledMetric(relativeTo: .footnote) private var labelLine: CGFloat = 18
    @State private var selected: String?
    @State private var original: CGImage?
    @State private var originalSize: CGSize?
    @State private var replacement: Data?
    @State private var replaced: CGImage?
    @State private var choosing = false
    @State private var chooseLayer = false
    @State private var busy = false
    @State private var exporting = false
    @State private var exported = false
    @State private var document: StudioDataDocument?
    @State private var problem: (title: String, detail: String)?
    @State private var search = ""
    @State private var validTask = UUID()
    @State private var defaultName = "Edited.tendies"
    /// Where someone was going while a replacement was still waiting to be exported.
    private enum Exit { case picture(String), project }
    @State private var leaving: Exit?

    private static let sample = Bundle.main.url(forResource: "AssayCanvasSample", withExtension: "zip")
    private var isSample: Bool { project != nil && project == Self.sample }
    private var images: [String] { (index?.images ?? []).filter { search.isEmpty || $0.matches(typed: search) } }
    private var replaceable: Bool { selected.map { CanvasIndex.ext($0) == "png" } ?? false }

    var body: some View {
        Page("Canvas", second: second, hue: .sky, art: index == nil ? .canvas : nil, desk: selected == nil ? 0 : 168) {
            if let index {
                if let original, let selected {
                    VStack(alignment: .leading, spacing: 18) {
                        stage(original).frame(maxWidth: .infinity).opacity(busy ? 0.6 : 1)
                        about(selected)
                    }
                } else if busy {
                    Slab { WorkingRow("Reading the pictures") }
                }
                if let problem { Slab { Notice(.problem, problem.title, detail: problem.detail).outcome() } }
                if exported { Slab { Notice(.success, "Edited copy exported", detail: "Check it in your wallpaper app. Assay hasn’t tested system playback.").outcome() } }
                strip(index)
                file(index)
            } else {
                opening
            }
        }
        .modifier(CanvasBar(busy: busy, open: index != nil, replaceable: replaceable, replaced: replacement != nil,
                            choose: chooseProject, replace: { chooseLayer = true; choosing = true }, export: exportProject))
        .animation(Motion.settle, value: selected)
        .animation(Motion.settle, value: replacement)
        .fileImporter(isPresented: $choosing, allowedContentTypes: chooseLayer ? [.image] : [.data]) { result in
            if let refusal = result.refusal { problem = ("Not opened", refusal) }
            guard case .success(let url) = result else { return }
            if chooseLayer { replace(url) } else { open(url) }
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .data, defaultFilename: defaultName) { result in
            document = nil
            switch result {
            case .success: exported = true
            case .failure(let error): if (error as NSError).code != NSUserCancelledError { problem = ("Not exported", "The edited copy could not be saved there. Try another folder.") }
            }
        }
        .previewAsk(Binding(get: { leaving != nil }, set: { leaving = $0 ? .project : nil }))
        // An alert, because a tap on another picture isn't meant to throw anything away.
        .alert("Leave your replacement?", isPresented: Binding(get: { leaving != nil }, set: { if !$0 { leaving = nil } }), presenting: leaving) { exit in
            Button("Discard replacement", role: .destructive) {
                switch exit {
                case .picture(let name): load(name)
                // The replacement goes once another project is open. Backing out of Files keeps it.
                case .project: chooseProject()
                }
            }
            Button("Stay here", role: .cancel) { }
        } message: { _ in Text("It hasn’t been exported. The file you opened is unchanged.") }
        .task { await preview() }
        .onDisappear { validTask = UUID(); busy = false }
    }

    private var second: String {
        guard let index else { return "Swap the pictures in a wallpaper file." }
        let count = index.images.isEmpty ? "No pictures" : index.images.count.of("picture")
        return isSample ? "Sample artwork. \(count)." : "\(count) in this file."
    }

    // MARK: Nothing open

    @ViewBuilder private var opening: some View {
        EmptyPlate("Bring a wallpaper project.", detail: "Assay reads the pictures inside it on this phone. Your changes go into a new copy.") {
            if busy { WorkingRow("Reading the file") } else if Self.sample != nil {
                Button("Look at the sample") { if let url = Self.sample { open(url) } }.buttonStyle(SmallButtonStyle())
            }
        }
        if let problem { Slab { Notice(.problem, problem.title, detail: problem.detail).outcome() } }
        Slab("What it can read", note: "No project scripts or animations are executed. The included art sample is not a system wallpaper installation.") {
            ValueRow("Projects", ".tendies or ZIP")
            ValueRow("Pictures", "PNG, JPEG, HEIC, WebP")
            ValueRow("Pictures it can replace", "PNG")
        }
    }

    // MARK: The picture

    /// The picture on its own, or what is in the file beside what will take its place.
    @ViewBuilder private func stage(_ original: CGImage) -> some View {
        if let replaced {
            HStack(alignment: .center, spacing: 10) {
                VStack(spacing: 9) { framed(original, height: 236); Text("In the file").typeStyle(.sub).foregroundStyle(t.ink2) }
                Image(systemName: "arrow.right").font(.title3.weight(.semibold)).foregroundStyle(t.ink).padding(.bottom, 28).accessibilityLabel("becomes")
                VStack(spacing: 9) { framed(replaced, height: 236, raised: true); Text("Your picture").typeStyle(.sub).fontWeight(.semibold).foregroundStyle(t.ink) }
            }
        } else {
            framed(original, height: 330, raised: true)
        }
    }

    @ViewBuilder private func framed(_ image: CGImage, height: CGFloat, raised: Bool = false) -> some View {
        let picture = Image(decorative: image, scale: 1).resizable().scaledToFit().background { if image.hasClearParts { Checks() } }.accessibilityIgnoresInvertColors()
        let ready = picture.accessibilityLabel(raised && replaced != nil ? "Replacement artwork" : "Selected artwork")
        if raised { ready.workSurface(radius: 20).frame(maxHeight: height) } else {
            ready.clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(t.edge(0.14), lineWidth: 1) }.frame(maxHeight: height)
        }
    }

    private func about(_ name: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: (name as NSString).lastPathComponent.breakable).typeStyle(.title).foregroundStyle(t.ink)
                if isSample { DemoStamp(text: "Sample") }
            }
            if let folder = folders[name] { Text(verbatim: "In \(folder)").typeStyle(.sub).foregroundStyle(t.ink2) }
            if let size = originalSize { Text("\(CanvasIndex.ext(name).uppercased()), \(Int(size.width)) × \(Int(size.height)) pixels").typeStyle(.sub).foregroundStyle(t.ink2) }
            if !replaceable { Text("Only PNG pictures can be replaced.").typeStyle(.sub).foregroundStyle(t.ink2) }
            if replacement != nil {
                Text("Centre-cropped to the original’s size.").typeStyle(.sub).foregroundStyle(t.ink2)
                Button("Discard replacement") { load(name) }.buttonStyle(SmallButtonStyle()).disabled(busy).padding(.top, 8)
            }
        }
        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: The others

    @ViewBuilder private func strip(_ index: CanvasIndex) -> some View {
        if index.images.isEmpty {
            EmptyPlate("No pictures to show.", detail: "This project has no PNG, JPEG, HEIC or WebP inside.")
        } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle("Pictures"); Spacer(minLength: 8)
                    Text(search.isEmpty ? "By file name" : "\(images.count) of \(index.images.count)").typeStyle(.sub).foregroundStyle(t.ink2).monospacedDigit()
                }
                if index.images.count > 8 { SearchField("Find by name or folder", text: $search) }
                if images.isEmpty { Text("No picture or folder has “\(search)” in its name.").typeStyle(.body).foregroundStyle(t.ink2) }
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(images, id: \.self) { name in
                            Button { pick(name) } label: { CanvasThumb(project: project, name: name, folder: folders[name], selected: name == selected, replaced: name == selected ? replaced : nil) }
                                .buttonStyle(CardButtonStyle()).disabled(busy)
                                .accessibilityAddTraits(name == selected ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, Metrics.margin)
                }
                .id(opened)
                .scrollIndicators(.hidden).padding(.horizontal, -Metrics.margin).frame(height: images.isEmpty ? 0 : 144 + labelLine * (folders.isEmpty ? 1 : 2))
            }
        }
    }

    private func file(_ index: CanvasIndex) -> some View {
        Slab("This project", note: "No project scripts or animations are executed. " + (isSample ? "The included art sample is not a system wallpaper installation." : "The file you opened is not edited by Assay.")) {
            ValueRow("Name", project?.lastPathComponent ?? "Archive")
            ValueRow("Files inside", "\(index.fileCount)")
            ValueRow("Animation files (CAML)", "\(index.camlCount)")
            RowAction("Another project", verb: "Choose") { if unsaved { leaving = .project } else { chooseProject() } }.disabled(busy)
        }
    }

    // MARK: Work

    private func pick(_ name: String) {
        guard name != selected else { return }
        Haptics.selection()
        if unsaved { leaving = .picture(name) } else { load(name) }
    }

    private var unsaved: Bool { replacement != nil && !exported }
    private func chooseProject() { chooseLayer = false; choosing = true }

    private func begin() -> UUID { let token = UUID(); validTask = token; busy = true; problem = nil; return token }

    private func open(_ url: URL) {
        let token = begin()
        Task {
            do {
                let (found, places) = try await Task.detached { let found = try CanvasArchive.inspect(url); return (found, found.foldersOfTwins) }.value
                guard validTask == token else { return }
                opened = UUID(); folders = places; project = url; index = found; selected = nil; original = nil; originalSize = nil; replacement = nil; replaced = nil; exported = false; search = ""; busy = false
                if let first = found.images.first { load(first) }
            } catch { failed(token, .open, error) }
        }
    }

    /// The picture on screen stays until the next one is ready.
    private func load(_ name: String) {
        guard let url = project else { return }
        let token = begin()
        Task {
            do {
                let (image, w, h) = try await Task.detached {
                    let data = try CanvasArchive.asset(url, name), (w, h) = try StudioArtwork.dimensions(data)
                    return (try StudioArtwork.readBytes(data, pixels: 1200), w, h)
                }.value
                guard validTask == token else { return }
                originalSize = CGSize(width: w, height: h); original = image; selected = name; replacement = nil; replaced = nil; exported = false; busy = false
            } catch { failed(token, .look, error) }
        }
    }

    private func replace(_ url: URL) {
        guard let size = originalSize else { return }
        let token = begin()
        Task {
            do {
                let (data, image) = try await Task.detached {
                    let picked = try StudioArtwork.readImage(url, pixels: Int(max(size.width, size.height)))
                    let png = try StudioArtwork.fittedPNG(picked, width: Int(size.width), height: Int(size.height))
                    guard png.count <= CanvasIndex.fileCap else { throw CanvasFailure.limit }
                    return (png, try StudioArtwork.readBytes(png, pixels: 1200))
                }.value
                guard validTask == token else { return }
                replacement = data; replaced = image; exported = false; busy = false
            } catch { failed(token, .replace, error) }
        }
    }

    private func exportProject() {
        guard let url = project, let name = selected, let data = replacement else { return }
        let token = begin()
        Task {
            do {
                let copy = try await Task.detached { try CanvasArchive.replacing(url, name, with: data) }.value
                guard validTask == token else { return }
                document = StudioDataDocument(copy)
                defaultName = url.deletingPathExtension().lastPathComponent + "-edited." + (url.pathExtension.lowercased() == "tendies" ? "tendies" : "zip")
                busy = false; exporting = true
            } catch { failed(token, .export, error) }
        }
    }

    private func failed(_ token: UUID, _ job: Job, _ error: Error) {
        guard validTask == token else { return }
        busy = false
        let reason = (error as? CanvasFailure)?.localizedDescription
        switch job {
        case .open: problem = ("Project not opened", reason ?? "Choose a local, unencrypted ZIP-format project.")
        case .look: problem = ("Picture not shown", reason ?? "It is too large or can’t be read. The other pictures still work.")
        case .replace: problem = ("Picture not used", reason == nil ? "Choose a supported image of up to 20 MB." : "Cropped to this size it is over 8 MB. Choose a simpler picture.")
        case .export: problem = ("Copy not made", reason ?? "The edited copy could not be put together. Your project is unchanged.")
        }
    }

    /// CI only: the bundled sample, and one of its pictures standing in for the other.
    private func preview() async {
        guard AssayPreviewArguments.values.contains("-canvasSample"), index == nil, let url = Self.sample else { return }
        open(url)
        guard AssayPreviewArguments.state("canvas-replaced") else { return }
        for _ in 0..<40 where selected == nil || busy { try? await Task.sleep(for: .milliseconds(50)) }
        guard let other = index?.images.last, let data = try? CanvasArchive.asset(url, other) else { return }
        replacement = data; replaced = try? StudioArtwork.readBytes(data, pixels: 1200)
    }
}

/// Follows the work: open a project, replace a picture, save the copy.
private struct CanvasBar: ViewModifier {
    let busy: Bool, open: Bool, replaceable: Bool, replaced: Bool
    let choose: () -> Void, replace: () -> Void, export: () -> Void

    func body(content: Content) -> some View {
        content.pinned(when: !open || replaced || replaceable) {
            if !open {
                Button("Choose from Files", action: choose).buttonStyle(PrimaryButtonStyle()).disabled(busy)
            } else if replaced {
                BarNote("Save it under a new name. The original stays as it is.")
                Button(busy ? "Making the copy" : "Export edited copy", action: export).buttonStyle(PrimaryButtonStyle()).disabled(busy)
            } else {
                Button("Choose a replacement", action: replace).buttonStyle(PrimaryButtonStyle()).disabled(busy)
            }
        }
    }
}

// MARK: - Thumbnails

/// Reads one small picture at a time, so opening a big project doesn't unpack all of it at once.
private actor CanvasThumbs {
    static let shared = CanvasThumbs()
    func read(_ url: URL, _ name: String) -> CGImage? {
        guard !Task.isCancelled, let data = try? CanvasArchive.asset(url, name) else { return nil }
        return try? StudioArtwork.readBytes(data, pixels: 260)
    }
}

private struct CanvasThumb: View {
    @Environment(\.theme) private var t
    let project: URL?, name: String, folder: String?, selected: Bool, replaced: CGImage?
    @State private var image: CGImage?
    @State private var unread = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: min(12, t.tileRadius), style: .continuous)
        VStack(spacing: 7) {
            ZStack {
                shape.fill(t.card)
                if let shown = replaced ?? image {
                    Image(decorative: shown, scale: 1).resizable().scaledToFill().background { if shown.hasClearParts { Checks() } }.accessibilityIgnoresInvertColors()
                } else if unread {
                    Image(systemName: "photo").font(.title3).foregroundStyle(t.ink2)
                }
            }
            .frame(width: 72, height: 112).clipShape(shape).overlay { shape.strokeBorder(t.edge(0.14), lineWidth: 1) }
            .padding(4)
            .overlay { RoundedRectangle(cornerRadius: min(12, t.tileRadius) + 4, style: .continuous).strokeBorder(selected ? t.ink : .clear, lineWidth: 2) }
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.caption.weight(.bold)) }
                    Text(verbatim: (name as NSString).lastPathComponent).typeStyle(.note).fontWeight(selected ? .semibold : nil).lineLimit(1).truncationMode(.middle)
                }
                .foregroundStyle(t.ink)
                if let folder { Text(verbatim: folder).typeStyle(.note).foregroundStyle(t.ink2).lineLimit(1).truncationMode(.middle) }
            }
            .frame(width: 84)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: (name as NSString).lastPathComponent + (folder.map { ", in \($0)" } ?? ""))).accessibilityValue(replaced == nil ? "" : "Replacement staged")
        .task(id: name) {
            guard let project else { return }
            image = await CanvasThumbs.shared.read(project, name); unread = image == nil
        }
    }
}

private extension CanvasIndex {
    /// Two layers can hold a picture with the same file name. For those, the folder nearest the picture that isn't shared by all of them.
    var foldersOfTwins: [String: String] {
        var found: [String: String] = [:]
        for twins in Dictionary(grouping: images, by: { ($0 as NSString).lastPathComponent }).values where twins.count > 1 {
            let paths = twins.map { Array($0.split(separator: "/").dropLast().reversed()) }
            for (name, path) in zip(twins, paths) {
                let telling = path.indices.first { depth in paths.contains { $0.count <= depth || $0[depth] != path[depth] } }
                found[name] = (telling ?? path.indices.last).map { String(path[$0]) } ?? "the top folder"
            }
        }
        return found
    }
}

/// Shows wherever a picture is see-through.
private struct Checks: View {
    @Environment(\.theme) private var t
    var body: some View {
        SwiftUI.Canvas { context, size in
            let side: CGFloat = 9
            var squares = Path()
            for row in 0...Int(size.height / side) {
                for column in stride(from: row % 2, through: Int(size.width / side), by: 2) { squares.addRect(CGRect(x: CGFloat(column) * side, y: CGFloat(row) * side, width: side, height: side)) }
            }
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(t.card))
            context.fill(squares, with: .color(t.ink.opacity(0.09)))
        }
        .accessibilityHidden(true)
    }
}
