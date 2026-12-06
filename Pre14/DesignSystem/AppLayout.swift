import SwiftUI

/// 余白（Figma の space/*）。4pt 刻み。
enum Spacing {
    static let s4: CGFloat = 4
    static let s8: CGFloat = 8
    static let s12: CGFloat = 12
    static let s16: CGFloat = 16
    static let s20: CGFloat = 20
    static let s24: CGFloat = 24
    static let s32: CGFloat = 32
    static let s40: CGFloat = 40

    /// 画面の左右の余白（space/screen）
    static let screen: CGFloat = s20
    /// 要素どうしの間隔（space/gap）
    static let gap: CGFloat = s12
}

/// 角丸（Figma の radius/*）。
enum Radius {
    /// 吹き出しの尾側・小タグ（radius/xs）
    static let xs: CGFloat = 4
    /// 写真のサムネイル（radius/photo）
    static let photo: CGFloat = 10
    /// 入力欄・吹き出し・シート内カード（radius/md）
    static let md: CGFloat = 16
    /// カード（FriendCard など）（radius/card）
    static let card: CGFloat = 24
    /// 丸・カプセル（radius/full）。SwiftUI では Circle() か Capsule() を使う
    static let full: CGFloat = 999
}

/// 不透明度（Figma の opacity/*）。
enum AppOpacity {
    /// 無効状態（opacity/disabled）
    static let disabled: Double = 0.4
}
