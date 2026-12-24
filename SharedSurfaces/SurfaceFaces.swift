import SwiftUI
import WidgetKit

// The faces of Assay outside Assay. They live here so the app can lay them out for a screenshot;
// Widgets/ decides which one iOS gets.

/// The pages a widget can open. The address only ever opens a page.
enum SurfaceLink: String {
    case clock, scenes, vault
    var url: URL { URL(string: "assay://open/" + rawValue)! }
    var title: String { switch self { case .clock: "Check the clock"; case .scenes: "Scenes"; case .vault: "File Vault" } }
}

/// Assay's own colours, or plain white where iOS takes the background away: StandBy, tinted and clear Home Screens.
struct SurfaceInk {
    let dark: Bool, plain: Bool
    init(_ scheme: ColorScheme, plain: Bool = false) { dark = scheme == .dark; self.plain = plain }

    var ink: Color { plain ? .white : dark ? Palette.paper : Palette.ink }
    var paper: Color { dark ? Color(hex: 0x0B0B0D) : Color(hex: 0xF3F2EE) }
    var hero: Color { plain ? .white.opacity(0.2) : dark ? Color(hex: 0x1D1D21) : Palette.ink }
    var heroInk: Color { plain ? .white : Palette.paper }
    var plane: Color { plain ? .clear : dark ? Color(hex: 0x3F3280) : Palette.lilac }
    func tile(_ hue: ModuleHue) -> Color { plain ? .white.opacity(0.13) : dark ? hue.darkTile : hue.tile }
}

/// The supplied glyphs, drawn from the same numbers as the app's assets. The widgets have no asset catalogue.
struct FoldGlyph: Shape {
    enum Name { case scenes, vault }
    let name: Name
    init(_ name: Name) { self.name = name }

    func path(in r: CGRect) -> Path {
        let u = min(r.width, r.height) / 24
        var p = Path()
        switch name {
        case .scenes:
            p.addRoundedRect(in: CGRect(x: 3.5, y: 4, width: 17, height: 16), cornerSize: CGSize(width: 3, height: 3))
            p.addLines([CGPoint(x: 7, y: 16.5), CGPoint(x: 11, y: 12), CGPoint(x: 13.6, y: 14.7), CGPoint(x: 15.6, y: 12.7), CGPoint(x: 18, y: 16.5)])
            p.addLines([CGPoint(x: 7.5, y: 8), CGPoint(x: 7.51, y: 8)])
        case .vault:
            p.addRoundedRect(in: CGRect(x: 3.5, y: 5, width: 17, height: 15), cornerSize: CGSize(width: 3, height: 3))
            p.addEllipse(in: CGRect(x: 8.5, y: 9, width: 7, height: 7))
            p.addLines([CGPoint(x: 12, y: 10), CGPoint(x: 12, y: 12.5), CGPoint(x: 13.8, y: 13.5)])
        }
        return p.strokedPath(StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
            .applying(CGAffineTransform(a: u, b: 0, c: 0, d: u, tx: r.midX - 12 * u, ty: r.midY - 12 * u))
    }
}

// MARK: - Home Screen

struct SmallFace: View {
    let look: SurfaceInk
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FoldMark().frame(width: 28, height: 40).widgetAccentable()
            Spacer(minLength: 0)
            Text(SurfaceLink.clock.title).font(.title2.weight(.heavy)).tracking(-0.4).minimumScaleFactor(0.6)
        }
        .foregroundStyle(look.ink).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine).accessibilityHint("Opens Assay")
    }
}

/// The clock check as the featured card, with two more places to go beside it.
struct MediumFace: View {
    let look: SurfaceInk
    var body: some View {
        HStack(spacing: 9) {
            Link(destination: SurfaceLink.clock.url) {
                VStack(alignment: .leading, spacing: 6) {
                    FoldMark().frame(width: 23, height: 33).widgetAccentable()
                    Spacer(minLength: 0)
                    Text(SurfaceLink.clock.title).font(.title3.weight(.heavy)).tracking(-0.4).minimumScaleFactor(0.6).multilineTextAlignment(.leading)
                }
                .foregroundStyle(look.heroInk).padding(13).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background { ContainerRelativeShape().fill(look.hero) }
                .background { ContainerRelativeShape().fill(look.plane).offset(x: 5, y: 6) }
            }
            .padding(.trailing, look.plain ? 0 : 5).padding(.bottom, look.plain ? 0 : 6)
            VStack(spacing: 9) { tile(.scenes, .scenes, .sky); tile(.vault, .vault, .peach) }
        }
    }

    private func tile(_ link: SurfaceLink, _ glyph: FoldGlyph.Name, _ hue: ModuleHue) -> some View {
        Link(destination: link.url) {
            HStack(spacing: 9) {
                FoldGlyph(glyph).frame(width: 23, height: 23).widgetAccentable()
                Text(link.title).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
            }
            .foregroundStyle(look.ink).padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background { ContainerRelativeShape().fill(look.tile(hue)) }
        }
    }
}

// MARK: - Lock Screen

struct CircularFace: View {
    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            FoldMark().frame(width: 25, height: 36).widgetAccentable()
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(SurfaceLink.clock.title).accessibilityHint("Opens Assay")
    }
}

struct RectangularFace: View {
    var body: some View {
        HStack(spacing: 9) {
            FoldMark().frame(width: 25, height: 36).widgetAccentable()
            VStack(alignment: .leading, spacing: 0) {
                Text(SurfaceLink.clock.title).font(.headline).minimumScaleFactor(0.75).widgetAccentable()
                Text("Opens Assay").font(.subheadline).foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

// MARK: - File Vault while it works

/// What was last reported, and when. No progress bar: iOS may pause the work and Assay can't promise the rest.
struct VaultBanner: View {
    let restoring: Bool, state: AssayVaultActivity.ContentState, stale: Bool
    var body: some View {
        HStack(alignment: .center, spacing: 13) {
            VaultPlate(size: 46)
            VaultWords(restoring: restoring, state: state, stale: stale)
            VaultSign(standing: state.standing(stale: stale))
        }
        .padding(16).accessibilityElement(children: .combine)
    }
}

struct VaultPlate: View {
    let size: CGFloat
    var body: some View {
        FoldGlyph(.vault).fill(Palette.ink).frame(width: size * 0.6, height: size * 0.6).frame(width: size, height: size)
            .background { RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).fill(Palette.peach) }
            .accessibilityHidden(true)
    }
}

struct VaultWords: View {
    let restoring: Bool, state: AssayVaultActivity.ContentState, stale: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(restoring ? "File restore" : "File checkpoint").font(.headline)
            Text(state.phase).font(.subheadline).foregroundStyle(Palette.paper.opacity(0.86))
            Group {
                if state.standing(stale: stale) == .quiet { Text("No recent update. Open Assay to check.") } else { Text("Updated \(Text(state.reported, style: .time))") }
            }
            .font(.footnote).foregroundStyle(Palette.paper.opacity(0.68))
        }
        .foregroundStyle(Palette.paper).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Only an ending has a sign, and only a verified one has the tick.
struct VaultSign: View {
    let standing: AssayVaultActivity.ContentState.Standing
    var body: some View {
        switch standing {
        case .working, .quiet:
            EmptyView()
        case .verified:
            Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(Palette.ink).frame(width: 30, height: 30)
                .background { Circle().fill(Palette.mint) }.accessibilityHidden(true)
        case .stopped:
            Image(systemName: "exclamationmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(Palette.paper).frame(width: 30, height: 30)
                .background { Circle().strokeBorder(Palette.paper, lineWidth: 2) }.accessibilityHidden(true)
        }
    }
}
