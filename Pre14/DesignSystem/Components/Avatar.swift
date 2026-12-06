import SwiftUI

/// 友達・自分のアイコン（Figma: Avatar）。円形、既定 64。
/// 写真がなければイニシャル＋グラデーション。FriendCard の中では 52。
struct Avatar: View {
    let initial: String
    var image: Image? = nil
    var size: CGFloat = 64
    /// 自分のアイコン（ホーム右上）はコーラル寄りのグラデーション
    var isMine: Bool = false

    var body: some View {
        ZStack {
            if let image {
                image.resizable().scaledToFill()
            } else {
                Rectangle().fill(isMine ? AppGradient.myAvatar : AppGradient.avatar)
                Text(initial)
                    .font(.system(size: size * 26 / 64, weight: .bold))
                    .foregroundStyle(Color.onAccent)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(Color.glassStroke, lineWidth: 1.5))
        .accessibilityLabel(initial)
    }
}
