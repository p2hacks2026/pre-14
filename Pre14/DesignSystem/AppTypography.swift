import SwiftUI

/// Figma の文字スタイル（Text Style）。フォントは iOS 標準（日本語はヒラギノ角ゴ）。字間は 0。
///
/// 使い方：
/// ```swift
/// Text("なかま").textStyle(.titleLarge)   // フォント＋行間
/// Text("11/24").font(.number)            // フォントだけ
/// ```
enum AppTextStyle: CaseIterable {
    /// 画面の大きな見出し（ホームの「なかま」など）Bold 34・行間130%
    case titleLarge
    /// シート・サブ画面の見出し Bold 28・行間130%
    case titleMedium
    /// カードの名前（FriendCard）Bold 20・行間140%
    case titleSmall
    /// リストの項目名・強調 Bold 17・行間150%
    case headline
    /// 本文・説明 Regular 15・行間160%
    case body
    /// ボタンの文字・本文の強調 Medium 15・行間160%
    case bodyEmphasis
    /// コメント本文・補足説明 Regular 13・行間160%
    case callout
    /// 節目ラベル・小見出し Bold 13・行間140%
    case label
    /// 日付・件数などの補足 Regular 12・行間140%
    case caption
    /// 最小の注記 Regular 11・行間140%
    case captionSmall
    /// 数字・日付（11/24 など）Regular 12・行間130%
    case number

    var size: CGFloat {
        switch self {
        case .titleLarge: 34
        case .titleMedium: 28
        case .titleSmall: 20
        case .headline: 17
        case .body, .bodyEmphasis: 15
        case .callout, .label: 13
        case .caption, .number: 12
        case .captionSmall: 11
        }
    }

    var weight: Font.Weight {
        switch self {
        case .titleLarge, .titleMedium, .titleSmall, .headline, .label: .bold
        case .bodyEmphasis: .medium
        case .body, .callout, .caption, .captionSmall, .number: .regular
        }
    }

    /// 行間（フォントサイズに対する倍率）
    var lineHeight: CGFloat {
        switch self {
        case .titleLarge, .titleMedium, .number: 1.3
        case .titleSmall, .label, .caption, .captionSmall: 1.4
        case .headline: 1.5
        case .body, .bodyEmphasis, .callout: 1.6
        }
    }

    var font: Font {
        let base = Font.system(size: size, weight: weight)
        // 数字は桁がずれないよう等幅数字にする
        return self == .number ? base.monospacedDigit() : base
    }

    /// SwiftUI の lineSpacing は行と行のすき間なので、行間の倍率から差を出す
    var lineSpacing: CGFloat {
        size * (lineHeight - 1)
    }
}

extension Font {
    static let titleLarge = AppTextStyle.titleLarge.font
    static let titleMedium = AppTextStyle.titleMedium.font
    static let titleSmall = AppTextStyle.titleSmall.font
    static let appHeadline = AppTextStyle.headline.font
    static let appBody = AppTextStyle.body.font
    static let bodyEmphasis = AppTextStyle.bodyEmphasis.font
    static let appCallout = AppTextStyle.callout.font
    static let label = AppTextStyle.label.font
    static let appCaption = AppTextStyle.caption.font
    static let captionSmall = AppTextStyle.captionSmall.font
    static let number = AppTextStyle.number.font
}

extension View {
    /// 文字スタイルのフォントと行間をまとめてつける
    func textStyle(_ style: AppTextStyle) -> some View {
        font(style.font).lineSpacing(style.lineSpacing)
    }
}
