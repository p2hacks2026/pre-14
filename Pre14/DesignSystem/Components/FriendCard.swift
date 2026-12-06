import SwiftUI

/// ホームの友達カード 高さ150（Figma: FriendCard）。
/// タップで2人のアルバムへ、＋で写真を追加。全体を NavigationLink にする場合は `onTap` を使わず包んでよい。
struct FriendCard: View {
    let name: String
    let caption: String
    var photo: Image? = nil
    var avatar: Image? = nil
    var onTap: () -> Void = {}
    let onAdd: () -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: onTap) {
                ZStack(alignment: .topLeading) {
                    background
                    HStack(spacing: Spacing.s12) {
                        Avatar(initial: String(name.prefix(1)), image: avatar, size: 52)
                        VStack(alignment: .leading, spacing: Spacing.s4) {
                            Text(name).textStyle(.titleSmall)
                            Text(caption).textStyle(.caption)
                        }
                        .foregroundStyle(Color.onPhoto)
                        Spacer(minLength: 0)
                    }
                    .padding(Spacing.s16)
                }
                .frame(maxWidth: .infinity, minHeight: 150, maxHeight: 150)
                .clipShape(RoundedRectangle(cornerRadius: Radius.card))
                .overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(Color.glassStroke, lineWidth: 1))
            }
            .buttonStyle(.plain)

            AddButton(action: onAdd)
                .padding(Spacing.s16)
        }
        .frame(height: 150)
    }

    private var background: some View {
        ZStack {
            if let photo {
                photo.resizable().scaledToFill()
            } else {
                Rectangle().fill(AppGradient.photoPlaceholder)
            }
            Rectangle().fill(AppGradient.photoScrim)
        }
    }
}
