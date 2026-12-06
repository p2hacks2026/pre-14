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
}
