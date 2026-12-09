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

/// Ver2 のガラス表現の濃さ（Figma: Prototype v2 の各レイヤー）。
///
/// カードと言葉の丸は color/glass・glass-strong・glass-stroke（14%・22%・30%）で足りるので、ここには入れない。
/// 言葉カードの白 38%／縁 75% だけは変数がないので、ここにまとめる。
/// Spec v2「6. 要確認：ガラス表現の値を変数にするか」が決まったら、Assets.xcassets の色に移す。
enum GlassOpacity {
    /// 言葉カード（WordChip）の塗り
    static let wordFill: Double = 0.38
    /// 言葉カード（WordChip）の縁
    static let wordStroke: Double = 0.75
}

/// Ver2 のガラスの影（Figma: Friend card・My card・言葉カードの Drop shadow）。
enum GlassShadow {
    /// カード：y 4・ぼかし 12・黒 12%
    static let card = (color: Color.black.opacity(0.12), radius: CGFloat(6), y: CGFloat(4))
    /// 言葉カード：y 2・ぼかし 8・紺 18%（#4D6699）
    static let word = (color: Color(hex: 0x4D6699, opacity: 0.18), radius: CGFloat(4), y: CGFloat(2))
}
