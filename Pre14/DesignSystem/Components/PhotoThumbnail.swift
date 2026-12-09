import SwiftUI

/// 写真のサムネイル 80×80（Figma: Photo）。写真がなければダミーのグラデーション。
/// 角丸は radius/photo。ホームの友達カードの中（88）は radius/md。
struct PhotoThumbnail: View {
    var image: Image? = nil
    var size: CGFloat = 80
    var cornerRadius: CGFloat = Radius.photo

    var body: some View {
        ZStack {
            if let image {
                image.resizable().scaledToFill()
            } else {
                Rectangle().fill(AppGradient.photoPlaceholder)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
