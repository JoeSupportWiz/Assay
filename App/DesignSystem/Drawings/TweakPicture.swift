import SwiftUI

/// A small picture of what a setting changes: a detail of the screen seen front on.
/// The part that changes carries the risk colour. When it is hidden, only its trace is left.
struct PictureInk {
    var ground = Color(hex: 0xE6E4DD), screen = Color.white, bezel = Color(hex: 0x111113), dark = Color(hex: 0x2C2C31)
    var ink = Color(hex: 0x111113), rule = Color(hex: 0xD9D7D0), trace = Color(hex: 0xEFEDE8), traceLine = Color(hex: 0xB9B7AF)
    /// The changed part, what is printed on it, and the same colour as a line on the bare screen.
    var mark = Color(hex: 0xA5EBC8), markInk = Color(hex: 0x0C4A2E), line = Color(hex: 0x0C4A2E)
    var corner: CGFloat = 1

    static func light(_ tier: Tier) -> PictureInk { var p = PictureInk(); (p.mark, p.markInk) = lightMark(tier); p.line = p.markInk; return p }
    static func dark(_ tier: Tier) -> PictureInk {
        var p = PictureInk(ground: Color(hex: 0x26262B), screen: Color(hex: 0x0B0B0D), bezel: Color(hex: 0x82828B), dark: .black,
                           ink: Color(hex: 0xF4F4F6), rule: Color(hex: 0x34343A), trace: Color(hex: 0x1C1C20), traceLine: Color(hex: 0x5A5A62))
        switch tier {
        case .reversible: (p.mark, p.markInk) = (Color(hex: 0x5FD6A0), Color(hex: 0x06281A))
        case .caution: (p.mark, p.markInk) = (Color(hex: 0xF2CC55), Color(hex: 0x3A2A00))
        case .experimental: (p.mark, p.markInk) = (Color(hex: 0xFF9F73), Color(hex: 0x3D1503))
        }
        p.line = p.mark
        return p
    }
    static func millennium(_ tier: Tier) -> PictureInk {
        var p = light(tier); p.ground = Color(hex: 0xD6E3FA); p.bezel = Color(hex: 0x0B55DB); p.trace = Color(hex: 0xF4F2E8); p.corner = 0.45; return p
    }
    static func pinstripe(_ tier: Tier) -> PictureInk {
        var p = light(tier); p.ground = Color(hex: 0xD9DDE2); p.bezel = Color(hex: 0x1B1B1D); p.trace = Color(hex: 0xEEF0F2); p.corner = 0.8; return p
    }
    private static func lightMark(_ tier: Tier) -> (Color, Color) {
        switch tier {
        case .reversible: (Color(hex: 0xA5EBC8), Color(hex: 0x0C4A2E))
        case .caution: (Color(hex: 0xFFDB66), Color(hex: 0x5A3F00))
        case .experimental: (Color(hex: 0xFFBE9A), Color(hex: 0x6E2A08))
        }
    }
}

enum TweakPicture {
    static let size = CGSize(width: 76, height: 56)

    /// - Parameters:
    ///   - id: a catalogue entry, or a symptom that has no setting behind it.
    ///   - number: the current value of a setting that takes one.
    static func draw(_ context: GraphicsContext, id: String, on: Bool, number: Int? = nil, ink p: PictureInk) {
        var g = context
        g.clip(to: .soft(0, 0, size.width, size.height, 11 * p.corner))
        g.fill(Path(CGRect(origin: .zero, size: size)), p.ground)
        let hidden = !on
        switch id {
        case "SBHideLowPowerAlerts":
            phone(g, p, 3, -60, 70, 180); apps(g, p, rows: [4, 43])
            if on { trace(g, p, .soft(12, 13, 52, 31, 8 * p.corner)) } else {
                g.fill(.soft(12, 13, 52, 31, 8 * p.corner), p.mark)
                g.write("20%", 9.5, .bold, p.markInk, at: CGPoint(x: 38, y: 23))
                g.fill(.pill(22, 32.5, 32, 4.5), p.markInk)
            }
        case "SBNeverBreadcrumb":
            phone(g, p, 6, 5, 150, 200, radius: 26)
            g.write("9:41", 12.5, .semibold, p.ink, at: CGPoint(x: 23, y: 21), anchor: .leading, tracking: -0.3)
            if on { trace(g, p, .soft(21, 31, 46, 14, 7 * p.corner)) } else {
                g.fill(.soft(21, 31, 46, 14, 7 * p.corner), p.mark)
                g.stroke(.polyline([CGPoint(x: 29.5, y: 35), CGPoint(x: 26.5, y: 38), CGPoint(x: 29.5, y: 41)]), with: .color(p.markInk), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                g.write("Notes", 8.8, .semibold, p.markInk, at: CGPoint(x: 33, y: 38), anchor: .leading, tracking: -0.1)
            }
        case "SBDontDimOrLockOnAC":
            phone(g, p, 12, -70, 52, 112, radius: 13, screen: on ? p.mark : p.dark)
            g.fill(Path(CGRect(x: 36.3, y: 44, width: 3.4, height: 14)), p.bezel)
            g.fill(.soft(33.5, 41.5, 9, 6, 1.6), p.bezel)
            if on { sun(g, CGPoint(x: 38, y: 17), p.markInk) }
        case "SBDontLockAfterCrash":
            phone(g, p, 3, 4, 70, 180)
            padlock(g, CGPoint(x: 38, y: 32), open: on, fill: on ? p.mark : p.rule, ink: on ? p.line : p.ink)
        case "LockScreenFootnote":
            phone(g, p, 3, -130, 70, 182)
            g.fill(.ring(16, 36, 5.5), p.rule); g.fill(.ring(60, 36, 5.5), p.rule); g.fill(.pill(27, 45, 22, 2.4), p.ink)
            if on { g.fill(.soft(17, 12, 42, 13, 4 * p.corner), p.mark); g.fill(.pill(23, 17, 30, 3), p.markInk) } else {
                trace(g, p, .soft(17, 12, 42, 13, 4 * p.corner)); g.fill(Path(CGRect(x: 23, y: 15.5, width: 1.4, height: 6)), p.line)
            }
        case "NoLiquidClock":
            phone(g, p, 3, 4, 70, 180); g.fill(.pill(28, 14, 20, 3), p.rule)
            if hidden { for (dx, dy) in [(-0.9, 0.0), (0.9, 0), (0, -0.9), (0, 0.9)] { clock(g, at: CGPoint(x: 38 + dx, y: 34 + dy), p.markInk) } }
            clock(g, at: CGPoint(x: 38, y: 34), on ? p.ink : p.mark)
        case "DisableSecondsHand":
            phone(g, p, 3, 4, 70, 180)
            let c = CGPoint(x: 38, y: 34)
            g.fill(.ring(c.x, c.y, 17), p.trace); g.stroke(.ring(c.x, c.y, 17), with: .color(p.ink), lineWidth: 1.6)
            hand(g, c, to: CGPoint(x: 31, y: 27), 2.6, p.ink); hand(g, c, to: CGPoint(x: 47, y: 24.5), 2.6, p.ink)
            if hidden { hand(g, c, to: CGPoint(x: 42, y: 48), 1.8, p.line); g.fill(.ring(c.x, c.y, 3), p.mark) }
            else { g.stroke(.polyline([c, CGPoint(x: 42, y: 48)]), with: .color(p.traceLine), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2])) }
            g.fill(.ring(c.x, c.y, 1.8), p.ink)
        case "SBMinimumLockscreenIdleTime":
            phone(g, p, 3, 4, 70, 180)
            let c = CGPoint(x: 38, y: 34), share = Double(min(max(number ?? 0, 0), 300)) / 300
            g.stroke(.ring(c.x, c.y, 14.5), with: .color(p.rule), lineWidth: 4.2)
            if let number {
                var arc = Path()
                arc.addArc(center: c, radius: 14.5, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * share), clockwise: false)
                g.stroke(arc, with: .color(p.line), style: StrokeStyle(lineWidth: 4.2, lineCap: .round))
                g.write("\(number)", 10, .bold, p.ink, at: c)
            } else { hand(g, c, to: CGPoint(x: 38, y: 26), 2, p.ink); hand(g, c, to: CGPoint(x: 43, y: 34), 2, p.ink) }
        case "BKDigitizerVisualizeTouches":
            phone(g, p, 3, -60, 70, 180); apps(g, p, rows: [6, 22.5, 39])
            if on { g.fill(.ring(45, 28, 9.5), p.mark); g.stroke(.ring(45, 28, 9.5), with: .color(p.line), lineWidth: 1.6) }
        case "BKHideAppleLogoOnLaunch":
            phone(g, p, 3, -60, 70, 180, screen: p.dark)
            if on { g.stroke(.ring(38, 21, 8.5), with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 1.2, dash: [2.6, 2.2])) } else { g.fill(.ring(38, 21, 8.5), p.mark) }
            g.fill(.pill(23, 40, 30, 3), .white.opacity(0.25)); g.fill(.pill(23, 40, 13, 3), .white.opacity(0.85))
        case "PlaySoundOnPaste":
            clipboard(g, p, CGPoint(x: 28, y: 29))
            for (i, radius) in [CGFloat(8), 14, 20].enumerated() {
                var wave = Path()
                wave.addArc(center: CGPoint(x: 39, y: 29), radius: radius, startAngle: .degrees(-38), endAngle: .degrees(38), clockwise: false)
                g.stroke(wave, with: .color(on ? p.line : p.traceLine), style: StrokeStyle(lineWidth: on ? 2.4 : 1.2, lineCap: .round, dash: on ? [] : [2, 2.4]))
                if on && i == 0 { g.fill(.ring(41.5, 29, 2.6), p.mark) }
            }
        case "AnnounceAllPastes":
            phone(g, p, 3, 4, 70, 180)
            let banner = Path.soft(10, 11, 56, 17, 6 * p.corner)
            if on {
                g.fill(banner, p.mark); g.fill(.soft(14, 15, 9, 9, 2.4), p.markInk)
                g.fill(.pill(27, 15.8, 32, 3), p.markInk); g.fill(.pill(27, 21, 22, 2.4), p.markInk.opacity(0.6))
            } else { trace(g, p, banner) }
            for (y, w) in [(CGFloat(36), CGFloat(48)), (42, 38), (48, 44)] { g.fill(.pill(14, y, w, 2.6), p.rule) }
        case "SBHomeSidebarIsPinned":
            g.fill(.soft(4, 9, 90, 60, 9 * p.corner), p.bezel); g.fill(.soft(7, 12, 84, 54, 6.5 * p.corner), p.screen)
            let panel = Path.soft(10, 15, 21, 60, 4.5 * p.corner)
            if on { g.fill(panel, p.mark); for y in [CGFloat(21), 29, 37, 45] { g.fill(.pill(13.5, y, 14, 3), p.markInk) } } else { trace(g, p, panel) }
            for x in [CGFloat(38), 53, 68] { for y in [CGFloat(18), 34, 50] { g.fill(.soft(x, y, 10, 10, 2.8 * p.corner), p.rule) } }
        case "SBShowAuthenticationEngineeringUI":
            phone(g, p, 3, 4, 70, 180)
            if on {
                var line = g; line.clip(to: .pill(14, 12, 48, 3.6))
                line.fill(Path(CGRect(x: 14, y: 12, width: 24, height: 3.6)), Color(hex: 0xE5484D)); line.fill(Path(CGRect(x: 38, y: 12, width: 24, height: 3.6)), Color(hex: 0x30A46C))
            } else { trace(g, p, .pill(14, 12, 48, 3.6)) }
            g.write("9:41", 19, .semibold, p.traceLine, at: CGPoint(x: 38, y: 35), tracking: -0.6)
        case "SBShowStatusBarOverridesForRecording":
            phone(g, p, 3, 4, 70, 180)
            let strip = Path.soft(9, 11, 58, 16, 8 * p.corner)
            if on {
                g.fill(strip, p.mark); g.write("9:41", 8.8, .bold, p.markInk, at: CGPoint(x: 15.5, y: 19), anchor: .leading, tracking: -0.2)
                g.statusGlyphs(at: CGPoint(x: 44.5, y: 16.6), scale: 0.26, p.markInk)
            } else { trace(g, p, strip) }
            for (y, w) in [(CGFloat(36), CGFloat(44)), (43, 34)] { g.fill(.pill(16, y, w, 3), p.rule) }
        case "AppStoreDebug":
            phone(g, p, 3, -60, 70, 180)
            for y in [CGFloat(6), 22] { g.fill(.soft(11, y, 11, 11, 3 * p.corner), p.rule); g.fill(.pill(26, y + 1.4, 22, 3), p.rule); g.fill(.pill(26, y + 6.8, 14, 2.4), p.rule); g.fill(.pill(54, y + 2.6, 12, 6), p.rule) }
            let row = Path.soft(9, 37, 58, 14, 4 * p.corner)
            if on { g.fill(row, p.mark); bug(g, CGPoint(x: 17.5, y: 44), p.markInk); g.fill(.pill(27, 42.5, 30, 3), p.markInk) } else { trace(g, p, row) }
        case "NotesDebugMode":
            g.fill(.soft(12, 7, 52, 70, 5 * p.corner), p.screen)
            g.fill(.pill(18, 13, 24, 3.4), p.ink)
            for (y, w) in [(CGFloat(21), CGFloat(38)), (27, 32)] { g.fill(.pill(18, y, w, 2.4), p.rule) }
            let block = Path.soft(16, 34, 44, 17, 3 * p.corner)
            if on { g.fill(block, p.mark); bug(g, CGPoint(x: 23.5, y: 42.5), p.markInk); g.fill(.pill(32, 38.6, 22, 2.4), p.markInk); g.fill(.pill(32, 43.8, 15, 2.4), p.markInk) } else { trace(g, p, block) }
        case "AirDropDisableTimeLimit":
            let c = CGPoint(x: 32, y: 31)
            for radius in [CGFloat(6), 12, 18] {
                var wave = Path()
                wave.addArc(center: c, radius: radius, startAngle: .degrees(130), endAngle: .degrees(410), clockwise: false)
                g.stroke(wave, with: .color(p.ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
            g.fill(.ring(c.x, c.y, 2.4), p.ink)
            g.fill(.ring(56, 40, 13), p.ground); g.fill(.ring(56, 40, 11), on ? p.mark : p.screen)
            if on {
                var loop = Path()
                loop.move(to: CGPoint(x: 56, y: 40)); loop.addCurve(to: CGPoint(x: 56, y: 40), control1: CGPoint(x: 63, y: 31), control2: CGPoint(x: 67, y: 47))
                loop.move(to: CGPoint(x: 56, y: 40)); loop.addCurve(to: CGPoint(x: 56, y: 40), control1: CGPoint(x: 49, y: 31), control2: CGPoint(x: 45, y: 47))
                g.stroke(loop, with: .color(p.markInk), lineWidth: 1.9)
            } else { g.write("10m", 7.6, .bold, p.ink, at: CGPoint(x: 56, y: 40), tracking: -0.2) }
        case "slow-backup":
            for (i, x) in [CGFloat(8), 20, 32, 44, 56].enumerated() {
                let sheet = Path.soft(x, 17, 11, 15, 2.6 * p.corner)
                if i == 2 || i == 3 { g.stroke(sheet, with: .color(p.traceLine), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2])) } else { g.fill(sheet, i < 2 ? p.ink : p.traceLine) }
            }
            g.fill(.pill(8, 39, 60, 5), p.screen); g.fill(.pill(8, 39, 27, 5), p.line)
        default:
            phone(g, p, 3, 4, 70, 180); g.fill(.soft(16, 16, 44, 22, 6 * p.corner), on ? p.mark : p.trace)
        }
    }

    // MARK: Parts

    private static func phone(_ g: GraphicsContext, _ p: PictureInk, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, radius: CGFloat = 14, screen: Color? = nil) {
        g.fill(.soft(x, y, w, h, radius * p.corner), p.bezel)
        g.fill(.soft(x + 3.2, y + 3.2, w - 6.4, h - 6.4, max(radius * p.corner - 3.2, 1)), screen ?? p.screen)
    }
    private static func apps(_ g: GraphicsContext, _ p: PictureInk, rows: [CGFloat]) {
        for y in rows { for i in 0..<4 { g.fill(.soft(11.5 + CGFloat(i) * 14, y, 11, 11, 3 * p.corner), p.rule) } }
    }
    private static func trace(_ g: GraphicsContext, _ p: PictureInk, _ shape: Path) {
        g.fill(shape, p.trace); g.stroke(shape, with: .color(p.traceLine), style: StrokeStyle(lineWidth: 1, dash: [2.6, 2.2]))
    }
    private static func clock(_ g: GraphicsContext, at point: CGPoint, _ colour: Color) { g.write("9:41", 22, .bold, colour, at: point, tracking: -1) }
    private static func hand(_ g: GraphicsContext, _ from: CGPoint, to: CGPoint, _ width: CGFloat, _ colour: Color) {
        g.stroke(.polyline([from, to]), with: .color(colour), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
    private static func sun(_ g: GraphicsContext, _ c: CGPoint, _ colour: Color) {
        g.stroke(.ring(c.x, c.y, 4.2), with: .color(colour), lineWidth: 1.8)
        for i in 0..<8 {
            let a = Double(i) * .pi / 4, dx = CGFloat(cos(a)), dy = CGFloat(sin(a))
            hand(g, CGPoint(x: c.x + dx * 8, y: c.y + dy * 8), to: CGPoint(x: c.x + dx * 9.8, y: c.y + dy * 9.8), 1.8, colour)
        }
    }
    private static func padlock(_ g: GraphicsContext, _ c: CGPoint, open: Bool, fill: Color, ink: Color) {
        var shackle = Path()
        let x = open ? c.x + 9 : c.x
        shackle.move(to: CGPoint(x: x - 6, y: c.y - 1)); shackle.addLine(to: CGPoint(x: x - 6, y: c.y - 6))
        shackle.addArc(center: CGPoint(x: x, y: c.y - 6), radius: 6, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        shackle.addLine(to: CGPoint(x: x + 6, y: c.y - (open ? 4 : 1)))
        g.stroke(shackle, with: .color(ink), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        g.fill(.soft(c.x - 10, c.y - 2, 20, 16, 4.5), ink); if fill != ink { g.fill(.soft(c.x - 7.6, c.y + 0.4, 15.2, 11.2, 2.6), fill) }
    }
    private static func clipboard(_ g: GraphicsContext, _ p: PictureInk, _ c: CGPoint) {
        g.fill(.soft(c.x - 13, c.y - 17, 26, 35, 5 * p.corner), p.bezel); g.fill(.soft(c.x - 10, c.y - 12.5, 20, 27.5, 2.6 * p.corner), p.screen)
        g.fill(.soft(c.x - 6.5, c.y - 20, 13, 7, 2.5), p.bezel)
        for (dy, w) in [(CGFloat(-6), CGFloat(13)), (0, 9), (6, 12)] { g.fill(.pill(c.x - 6.5, c.y + dy, w, 2.6), p.rule) }
    }
    private static func bug(_ g: GraphicsContext, _ c: CGPoint, _ colour: Color) {
        g.fill(Path(ellipseIn: CGRect(x: c.x - 2.8, y: c.y - 3, width: 5.6, height: 7)), colour)
        for dy in [CGFloat(-1.6), 0.6, 2.8] { for side in [CGFloat(-1), 1] { hand(g, CGPoint(x: c.x + side * 2.4, y: c.y + dy), to: CGPoint(x: c.x + side * 4.8, y: c.y + dy - 0.6), 0.9, colour) } }
    }
}
