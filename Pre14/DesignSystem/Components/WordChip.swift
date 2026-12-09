import SwiftUI

/// 言葉カード（Figma: 写真詳細の Chip・写真の確認／自分の写真一覧の Word）。
/// 背景ぼかし＋白 38% の塗り＋白 75% の縁 1pt＋影。カプセル形。
///
/// - `.regular`：写真詳細の「！ さよ のいいところ」の下に置く言葉（Callout）
/// - `.small`：写真の上に重ねる言葉。記号（！／¡）を前につける（Caption）
///
/// ```swift
/// WordChip(text: "やさしい")
/// WordChip(text: "やさしい", mark: .foundBy, size: .small)
/// ```
struct WordChip: View {
    enum Size { case regular, small }

    let text: String
    var mark: Mark? = nil
    var size: Size = .regular

    var body: some View {
        HStack(spacing: Spacing.s4) {
            if let mark {
                Text(mark.symbol).textStyle(.label)
            }
            Text(text).textStyle(size == .regular ? .callout : .caption)
        }
        .lineLimit(1)
        // 写真の上でも写真詳細の背景の上でも読めるよう、写真の上の文字色（両モード共通の白）にそろえる
        .foregroundStyle(size == .small ? Color.onPhoto : Color.textMain)
        .padding(.horizontal, size == .regular ? Spacing.s12 : Spacing.s8)
        .padding(.vertical, size == .regular ? Spacing.s8 : Spacing.s4)
        .background {
            ZStack {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(Color.onPhoto.opacity(GlassOpacity.wordFill))
            }
            .shadow(color: GlassShadow.word.color, radius: GlassShadow.word.radius, y: GlassShadow.word.y)
        }
        .overlay(Capsule().strokeBorder(Color.onPhoto.opacity(GlassOpacity.wordStroke), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
