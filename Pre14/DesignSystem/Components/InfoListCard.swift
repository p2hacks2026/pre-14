import SwiftUI

/// 項目名と値が並ぶガラスのカード（プロフィールの情報など）。値が空なら「未設定」と出す。
///
/// ```swift
/// InfoListCard(rows: [
///     .init(title: "ID", value: profile.publicID),
///     .init(title: "星座", value: profile.zodiac),
/// ])
/// ```
struct InfoListCard: View {
    struct Row: Identifiable {
        let title: String
        let value: String
        var id: String { title }
    }

    let rows: [Row]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 {
                    Rectangle().fill(Color.glassStroke).frame(height: 1)
                        .padding(.horizontal, Spacing.s16)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(row.title).foregroundStyle(Color.textSub)
                    Spacer(minLength: Spacing.s16)
                    Text(row.value.isEmpty ? "未設定" : row.value)
                        .fontWeight(row.value.isEmpty ? .regular : .medium)
                        .foregroundStyle(row.value.isEmpty ? Color.textSub : Color.textMain)
                        .multilineTextAlignment(.trailing)
                }
                .textStyle(.body)
                .padding(.horizontal, Spacing.s16)
                .padding(.vertical, Spacing.s12)
            }
        }
        .glassSurface(in: RoundedRectangle(cornerRadius: Radius.card))
    }
}
