import SwiftUI

/// ！と¡の記号（Figma: Mark）。
/// ！＝自分が書いた言葉（見つけた）、¡＝書いてもらった言葉（見つけられた）。
enum Mark: CaseIterable {
    /// ！ 見つけた
    case found
    /// ¡ 見つけられた
    case foundBy

    /// 記号
    var symbol: String {
        switch self {
        case .found: "！"
        case .foundBy: "¡"
        }
    }

    /// 見出しの言葉
    var title: String {
        switch self {
        case .found: "見つけた"
        case .foundBy: "見つけられた"
        }
    }
}

/// カードの「！ 8　¡ 12」（Figma: Friend card・My card の数）。
///
/// ```swift
/// MarkCounts(found: 8, foundBy: 12)
/// ```
struct MarkCounts: View {
    let found: Int
    let foundBy: Int

    var body: some View {
        HStack(spacing: Spacing.s16) {
            Text("\(Mark.found.symbol) \(found)")
            Text("\(Mark.foundBy.symbol) \(foundBy)")
        }
        .textStyle(.headline)
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Mark.found.title) \(found)、\(Mark.foundBy.title) \(foundBy)")
    }
}

/// My・友達のプロフィールの見出し「！ 見つけた 24」（Figma: Label・color/text-sub）。
///
/// ```swift
/// HStack {
///     MarkHeading(mark: .foundBy, count: 18)
///     Spacer()
///     SmallOutlineButton(title: "一覧") { ... }
/// }
/// ```
struct MarkHeading: View {
    let mark: Mark
    let count: Int

    var body: some View {
        Text("\(mark.symbol) \(mark.title) \(count)")
            .textStyle(.label)
            .foregroundStyle(Color.textSub)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
