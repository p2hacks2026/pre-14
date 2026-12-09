import SwiftUI

extension View {
    /// ガラスの面。iOS 26 以降は Liquid Glass、それ未満は半透明の面＋ふち線で近い見た目にする。
    @ViewBuilder
    func glassSurface<S: Shape>(in shape: S, strong: Bool = false) -> some View {
        if #available(iOS 26, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self
                .background(strong ? Color.glassStrong : Color.glass, in: shape)
                .overlay(shape.stroke(Color.glassStroke, lineWidth: 1))
        }
    }

    /// Ver2 のガラスのカード（Figma: My card・Friend card・友達の行）。
    /// 背景ぼかし＋白 14% の塗り（color/glass）＋白の縁 1pt（color/glass-stroke）＋影。角丸は radius/card。
    /// カードの縁にアクセントカラーは使わない（アクセントの縁はボタンだけ）。
    ///
    /// ```swift
    /// HStack { ... }
    ///     .padding(Spacing.s12)
    ///     .glassCard()
    /// ```
    func glassCard(cornerRadius: CGFloat = Radius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(Color.glass)
                }
                .shadow(color: GlassShadow.card.color, radius: GlassShadow.card.radius, y: GlassShadow.card.y)
            }
            .overlay(shape.strokeBorder(Color.glassStroke, lineWidth: 1))
            .contentShape(shape)
    }
}
