import SwiftUI

/// 写真の上に重ねる小さなラベル（「はじめまして」など）。写真の角に置く。
///
/// ```swift
/// PhotoThumbnail(image: image, size: 160)
///     .overlay(alignment: .topLeading) { PhotoTag(text: "はじめまして").padding(Spacing.s8) }
/// ```
struct PhotoTag: View {
    let text: String

    var body: some View {
        Text(text)
            .textStyle(.captionSmall)
            .fontWeight(.semibold)
            .foregroundStyle(Color.onPhoto)
            .padding(.horizontal, Spacing.s8)
            .padding(.vertical, Spacing.s4)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.onPhoto.opacity(0.3), lineWidth: 1))
    }
}
