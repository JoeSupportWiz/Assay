import SwiftUI

// Draws a CardDocument, back layer first, at whatever size it is given. The same view is used for the
// live preview on the desk and for the full-size PNG export, so a design looks the same in both. All
// sizes are fractions of the canvas, multiplied by the real width, so the picture scales exactly.

struct CardFace: View {
    let document: CardDocument
    var images: [UUID: CGImage] = [:]

    var body: some View {
        GeometryReader { proxy in
            let s = proxy.size
            ZStack {
                Rectangle().fill(CardFillStyle.style(document.background))
                ForEach(document.layers) { layer in
                    if layer.visible { place(layer, in: s) }
                }
            }
            .frame(width: s.width, height: s.height)
            .clipped()
        }
    }

    @ViewBuilder private func place(_ layer: CardLayer, in s: CGSize) -> some View {
        let tf = layer.transform
        content(layer, in: s)
            .scaleEffect(max(0.05, tf.scale))
            .rotationEffect(.degrees(tf.rotation))
            .opacity(max(0, min(1, tf.opacity)))
            .position(x: tf.x * s.width, y: tf.y * s.height)
    }

    @ViewBuilder private func content(_ layer: CardLayer, in s: CGSize) -> some View {
        switch layer.type {
        case .text: if let t = layer.text { textView(t, in: s) }
        case .symbol: if let sym = layer.symbol { symbolView(sym, in: s) }
        case .shape: if let sh = layer.shape { shapeView(sh, in: s) }
        case .image: if let im = layer.image { imageView(im, in: s) }
        }
    }

    // MARK: Kinds

    private func textView(_ text: CardText, in s: CGSize) -> some View {
        let radius = text.shadow ? s.width * 0.012 : 0
        return Text(verbatim: text.string)
            .font(.system(size: text.fontSize * s.width, weight: text.weight.ui, design: text.design.ui))
            .foregroundStyle(text.color.color)
            .multilineTextAlignment(text.align.ui)
            .lineLimit(max(1, text.lineLimit))
            .frame(width: max(1, text.boxWidth * s.width), alignment: text.align.frame)
            .shadow(color: .black.opacity(text.shadow ? 0.35 : 0), radius: radius, x: 0, y: radius * 0.4)
    }

    private func symbolView(_ sym: CardSymbol, in s: CGSize) -> some View {
        let radius = sym.shadow ? s.width * 0.012 : 0
        return Image(systemName: sym.name)
            .font(.system(size: sym.size * s.width, weight: sym.weight.ui))
            .foregroundStyle(sym.color.color)
            .shadow(color: .black.opacity(sym.shadow ? 0.3 : 0), radius: radius, x: 0, y: radius * 0.4)
    }

    @ViewBuilder private func shapeView(_ sh: CardShapeLayer, in s: CGSize) -> some View {
        let w = max(1, sh.width * s.width), h = max(1, sh.height * s.height)
        let style = CardFillStyle.style(sh.fill)
        let stroke = max(0.5, sh.strokeWidth * s.width)
        switch sh.form {
        case .rectangle:
            let shape = RoundedRectangle(cornerRadius: sh.corner * min(w, h), style: .continuous)
            if sh.strokeOnly { shape.strokeBorder(style, lineWidth: stroke).frame(width: w, height: h) }
            else { shape.fill(style).frame(width: w, height: h) }
        case .ellipse:
            if sh.strokeOnly { Ellipse().strokeBorder(style, lineWidth: stroke).frame(width: w, height: h) }
            else { Ellipse().fill(style).frame(width: w, height: h) }
        case .capsule:
            if sh.strokeOnly { Capsule().strokeBorder(style, lineWidth: stroke).frame(width: w, height: h) }
            else { Capsule().fill(style).frame(width: w, height: h) }
        case .line:
            Rectangle().fill(style).frame(width: w, height: stroke)
        }
    }

    @ViewBuilder private func imageView(_ im: CardImageLayer, in s: CGSize) -> some View {
        if let cg = images[im.assetID] {
            if im.fill {
                let scale = max(s.width / CGFloat(cg.width), s.height / CGFloat(cg.height)) * max(0.1, im.zoom)
                let iw = CGFloat(cg.width) * scale, ih = CGFloat(cg.height) * scale
                Image(decorative: cg, scale: 1).resizable().frame(width: iw, height: ih)
                    .offset(x: (iw - s.width) / 2 * im.offsetX, y: (ih - s.height) / 2 * im.offsetY)
                    .frame(width: s.width, height: s.height).clipped()
                    .accessibilityHidden(true)
            } else {
                let w = max(1, im.width * s.width), h = w * CGFloat(cg.height) / CGFloat(max(1, cg.width))
                Image(decorative: cg, scale: 1).resizable().scaledToFill()
                    .frame(width: w, height: h)
                    .clipShape(RoundedRectangle(cornerRadius: im.corner * w, style: .continuous))
                    .accessibilityHidden(true)
            }
        } else {
            let w = max(1, (im.fill ? 1 : im.width) * s.width), h = im.fill ? s.height : w * 0.66
            RoundedRectangle(cornerRadius: s.width * 0.02, style: .continuous)
                .fill(Color.black.opacity(0.18))
                .overlay { Image(systemName: "photo").font(.system(size: w * 0.18)).foregroundStyle(.white.opacity(0.6)) }
                .frame(width: w, height: h)
        }
    }
}

// MARK: - Fill and enum bridges

extension RGBA {
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
}

enum CardFillStyle {
    static func style(_ fill: CardFill) -> AnyShapeStyle {
        switch fill.kind {
        case .solid:
            return AnyShapeStyle(fill.primary.color)
        case .gradient:
            let ends = endpoints(fill.angle)
            let colors = (fill.colors.isEmpty ? [fill.primary] : fill.colors).map(\.color)
            return AnyShapeStyle(LinearGradient(colors: colors, startPoint: ends.0, endPoint: ends.1))
        }
    }

    /// 0° points left → right; the angle turns clockwise from there.
    static func endpoints(_ degrees: Double) -> (UnitPoint, UnitPoint) {
        let a = degrees * .pi / 180
        let dx = cos(a) / 2, dy = sin(a) / 2
        return (UnitPoint(x: 0.5 - dx, y: 0.5 - dy), UnitPoint(x: 0.5 + dx, y: 0.5 + dy))
    }
}

extension CardFontWeight {
    var ui: Font.Weight {
        switch self { case .light: .light; case .regular: .regular; case .medium: .medium; case .semibold: .semibold; case .bold: .bold; case .heavy: .heavy }
    }
}
extension CardFontDesign {
    var ui: Font.Design {
        switch self { case .standard: .default; case .rounded: .rounded; case .serif: .serif; case .monospaced: .monospaced }
    }
}
extension CardAlign {
    var ui: TextAlignment { switch self { case .leading: .leading; case .centre: .center; case .trailing: .trailing } }
    var frame: Alignment { switch self { case .leading: .leading; case .centre: .center; case .trailing: .trailing } }
}
