#if DEBUG
import SwiftUI

/// CI only: Assay outside Assay, laid out at the sizes iOS gives each surface on a small iPhone.
struct SurfaceBoard: View {
    @Environment(\.colorScheme) private var scheme
    private let tinted = AssayPreviewArguments.state("surfaces-tinted")
    private let time = Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: .now) ?? .now

    var body: some View {
        let look = SurfaceInk(scheme, plain: tinted)
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 22) {
                    widget(158, look.tile(.lilac)) { SmallFace(look: look).padding(16) }
                    VStack(alignment: .leading, spacing: 14) {
                        CircularFace().frame(width: 72, height: 72).background(.white.opacity(0.2), in: .circle)
                        RectangularFace().frame(width: 158, height: 72)
                    }
                    .foregroundStyle(.white)
                }
                widget(338, look.paper) { MediumFace(look: look).padding(11) }
                banner("Checking source")
                banner("Checking source", stale: true)
                banner(AssayVaultActivity.verified, finished: true)
                banner(AssayVaultActivity.stopped, finished: true)
            }
            .padding(.vertical, 20).frame(maxWidth: .infinity)
        }
        .background { LinearGradient(colors: scheme == .dark ? [Color(hex: 0x2C3E57), Color(hex: 0x101822)] : [Color(hex: 0x9DB4CC), Color(hex: 0x5F7C99)], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }
    }

    private func widget<Face: View>(_ width: CGFloat, _ paper: Color, @ViewBuilder face: () -> Face) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        return face().frame(width: width, height: 158).background(tinted ? .black.opacity(0.32) : paper).clipShape(shape).containerShape(shape)
    }

    private func banner(_ phase: String, stale: Bool = false, finished: Bool = false) -> some View {
        VaultBanner(restoring: finished, state: .init(phase: phase, reported: time, finished: finished), stale: stale)
            .frame(width: 359).background(Palette.ink).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}
#endif
