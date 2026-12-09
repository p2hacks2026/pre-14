import SwiftUI

/// 言葉の丸（Figma: WordBubble、サイズ M＝88pt）。もらった言葉を1つ入れる。
/// 白 22% の塗り（color/glass-strong）＋背景ぼかし＋影。My・友達のプロフィールでは名前を出さない。
///
/// ```swift
/// WordBubble(word: "聞き上手")
/// WordBubble(word: "聞き上手", friendName: "さよ")   // 名前を出すとき
/// ```
struct WordBubble: View {
    /// サイズ M。Spec v2 では全部同じ大きさ
    static let defaultSize: CGFloat = 88

    let word: String
    /// 言葉をくれた友達の名前。nil なら出さない（Figma の「友達の名前を表示」オフ）
    var friendName: String? = nil
    var size: CGFloat = WordBubble.defaultSize

    var body: some View {
        VStack(spacing: 0) {
            Text(word)
                .textStyle(.bodyEmphasis)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            if let friendName {
                Text(friendName)
                    .textStyle(.captionSmall)
                    .foregroundStyle(Color.textSub)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(Color.textMain)
        .padding(.horizontal, Spacing.s4)
        .frame(width: size, height: size)
        .background {
            ZStack {
                Circle().fill(.ultraThinMaterial)
                Circle().fill(Color.glassStrong)
            }
            .shadow(color: GlassShadow.card.color, radius: GlassShadow.card.radius, y: GlassShadow.card.y)
        }
        .overlay(Circle().strokeBorder(Color.glassStroke, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// 言葉の丸を、2個・3個・2個…と互い違いに重ねて並べる（Figma: WordCluster）。
/// 横は 8pt あけ、縦は丸の大きさより 8pt 詰めて、蜂の巣のように見せる。
///
/// ```swift
/// WordCluster(words: ["話しやすい", "聞き上手", "がんばりや", "笑顔がすてき", "オシャレ"])
/// ```
struct WordCluster: View {
    let words: [String]
    var bubbleSize: CGFloat = WordBubble.defaultSize
    /// 丸を押したときの処理（言葉の並びの番号が渡る）。nil なら押せない
    var onTap: ((Int) -> Void)? = nil

    var body: some View {
        VStack(spacing: -Spacing.s8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: Spacing.s8) {
                    ForEach(row, id: \.offset) { item in
                        if let onTap {
                            Button { onTap(item.offset) } label: {
                                WordBubble(word: item.element, size: bubbleSize)
                            }
                            .buttonStyle(.plain)
                        } else {
                            WordBubble(word: item.element, size: bubbleSize)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// 2個・3個を交互にして行に分ける
    private var rows: [[EnumeratedSequence<[String]>.Element]] {
        var result: [[EnumeratedSequence<[String]>.Element]] = []
        var row: [EnumeratedSequence<[String]>.Element] = []
        for item in words.enumerated() {
            row.append(item)
            if row.count == (result.count.isMultiple(of: 2) ? 2 : 3) {
                result.append(row)
                row = []
            }
        }
        if !row.isEmpty { result.append(row) }
        return result
    }
}
