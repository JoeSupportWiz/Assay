import SwiftUI
import UniformTypeIdentifiers
import ImageIO

/// Renders a new PNG on this phone. Never reads the user's wallpaper or installs a profile.
struct SceneWallpaperOutput: View {
    enum Style: String, CaseIterable, Identifiable {
        case paper = "Paper", gradient = "Gradient"
        var id: String { rawValue }
    }
    private enum Outcome { case notDrawn, notSaved, saved }

    @Environment(\.theme) private var t
    let palette: WallpaperPalette
    @State private var style = Style.paper
    @State private var doc: WallpaperPNG?
    @State private var presenting = false
    @State private var rendering = false
    @State private var outcome: Outcome?

    /// This display's own pixels, upright.
    private var pixels: (width: Int, height: Int) {
        let bounds = UIScreen.main.nativeBounds
        return (Int(min(bounds.width, bounds.height)), Int(max(bounds.width, bounds.height)))
    }

    var body: some View {
        Slab("Wallpaper", note: "Made from this scene’s colours. Save it in Files, then use Photos or Wallpaper Settings to set it yourself.") {
            HStack(alignment: .top, spacing: 16) { ForEach(Style.allCases) { preview($0) } }.padding(.vertical, 5)
            if rendering {
                WorkingRow("Drawing \(pixels.width) × \(pixels.height) pixels")
            } else {
                RowAction("Export PNG", detail: "\(pixels.width) × \(pixels.height) pixels, this display’s size", verb: "Export", action: export)
            }
            switch outcome {
            case .notDrawn: Notice(.problem, "The picture wasn’t made", detail: "Try again. If it keeps failing, close other apps first.").outcome()
            case .notSaved: Notice(.problem, "The picture wasn’t saved", detail: "Try another folder in Files.").outcome()
            case .saved: Notice(.success, "\(style.rawValue) saved", detail: "Your wallpaper hasn’t changed. Set it from Files, Photos or Settings.").outcome()
            case nil: EmptyView()
            }
        }
        .animation(Motion.settle, value: rendering)
        // The scene has other colours now, so this isn't the picture that was saved.
        .onChange(of: palette) { outcome = nil }
        .fileExporter(isPresented: $presenting, document: doc, contentType: .png, defaultFilename: "Assay-wallpaper.png") { result in
            doc = nil
            switch result {
            case .success: outcome = .saved
            case .failure(let error): if (error as NSError).code != NSUserCancelledError { outcome = .notSaved }
            }
        }
    }

    private func preview(_ option: Style) -> some View {
        let selected = style == option, shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button { withAnimation(Motion.settle) { style = option; outcome = nil }; Haptics.selection() } label: {
            VStack(spacing: 8) {
                Group {
                    // The same colours, order and direction as the file.
                    if option == .paper { SceneArt(palette) } else { LinearGradient(colors: palette.colors, startPoint: .topLeading, endPoint: .bottomTrailing) }
                }
                .frame(width: 92, height: 92 * CGFloat(pixels.height) / CGFloat(max(pixels.width, 1)))
                .accessibilityIgnoresInvertColors()
                .clipShape(shape).overlay { shape.strokeBorder(t.edge(0.16), lineWidth: 1) }
                .padding(4).overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(selected ? t.ink : .clear, lineWidth: 2) }
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                    Text(option.rawValue).typeStyle(.sub).fontWeight(selected ? .semibold : nil)
                }
                .foregroundStyle(t.ink)
            }
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .ignore).accessibilityLabel("\(option.rawValue) wallpaper").accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func export() {
        let swatches = palette.hex, style = style, (width, height) = pixels
        rendering = true; outcome = nil
        Task {
            let bytes = await Task.detached(priority: .userInitiated) { Self.render(style, swatches, width, height) }.value
            rendering = false
            guard let bytes else { outcome = .notDrawn; return }
            doc = WallpaperPNG(bytes: bytes); presenting = true
        }
    }

    nonisolated private static func colour(_ hex: UInt32) -> CGColor {
        CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
    nonisolated private static func render(_ style: Style, _ colours: [UInt32], _ w: Int, _ h: Int) -> Data? {
        guard colours.count >= 2, w > 0, h > 0, w <= 4096, h <= 5000, w * h <= 10_000_000,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let cg = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        if style == .paper, colours.count == 5 {
            // Core Graphics counts up from the bottom, the drawing counts down from the top.
            cg.translateBy(x: 0, y: CGFloat(h)); cg.scaleBy(x: 1, y: -1)
            cg.setFillColor(colour(colours[0])); cg.fill(CGRect(x: 0, y: 0, width: w, height: h))
            for sheet in ScenePaper.sheets(colours, in: CGSize(width: w, height: h)) {
                cg.addPath(sheet.path.cgPath); cg.setFillColor(colour(colours[sheet.colour])); cg.fillPath()
            }
        } else {
            guard let gradient = CGGradient(colorsSpace: space, colors: colours.prefix(8).map(colour) as CFArray, locations: nil) else { return nil }
            cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: h), end: CGPoint(x: w, y: 0), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        guard let image = cg.makeImage() else { return nil }
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, nil)
        return CGImageDestinationFinalize(target) ? data as Data : nil
    }
}

private struct WallpaperPNG: FileDocument {
    static let readableContentTypes: [UTType] = [.png]
    var bytes: Data
    init(bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: bytes) }
}
