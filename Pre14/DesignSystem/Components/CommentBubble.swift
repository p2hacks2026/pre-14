import SwiftUI

/// 写真のコメントの吹き出し（Figma: CommentBubble）。
/// Friend は左、Mine は右。話し手側の角だけ小さい角丸（radius/xs）にして尾にする。
struct CommentBubble: View {
    enum Side { case friend, mine }

    let text: String
    var side: Side = .friend

    var body: some View {
        let big = Radius.md, small = Radius.xs
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: big,
            bottomLeadingRadius: side == .friend ? small : big,
            bottomTrailingRadius: side == .mine ? small : big,
            topTrailingRadius: big
        )
        HStack {
            if side == .mine { Spacer(minLength: Spacing.s40) }
            Text(text)
                .textStyle(.callout)
                .foregroundStyle(side == .mine ? Color.onAccent : Color.textMain)
                .padding(.horizontal, Spacing.s16)
                .padding(.vertical, Spacing.s12)
                .background {
                    if side == .mine {
                        shape.fill(Color.accent)
                    } else {
                        shape.fill(Color.glassStrong)
                    }
                }
            if side == .friend { Spacer(minLength: Spacing.s40) }
        }
    }
}
