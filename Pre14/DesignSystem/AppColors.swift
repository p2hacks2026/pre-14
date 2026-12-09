import SwiftUI

/// Figma の変数コレクション「クリオネ G-2」の色。
/// 値は Assets.xcassets の Color Set に入っていて、Light／Dark で自動で切り替わる。
/// 画面のコードでは色の値を直接書かず、ここの名前を使う。
extension Color {
    /// 画面の背景（color/base）
    static let base = Color("Base")
    /// 乳白。面・文字・線（color/milk）
    static let milk = Color("Milk")
    /// アクセントのコーラル（color/accent）
    static let accent = Color("Accent")
    /// アクセントを押したとき（color/accent-pressed）
    static let accentPressed = Color("AccentPressed")
    /// コーラルの上の文字（color/on-accent）
    static let onAccent = Color("OnAccent")
    /// 削除などの危険な操作（color/danger）
    static let danger = Color("Danger")
    /// メインの文字色（color/text）
    static let textMain = Color("Text")
    /// 補足の文字色。日付・件数など（color/text-sub）
    static let textSub = Color("TextSub")
    /// 写真の上の文字。両モード共通（color/on-photo）
    static let onPhoto = Color("OnPhoto")
    /// ガラスの面・弱（color/glass）
    static let glass = Color("Glass")
    /// ガラスの面・強（color/glass-strong）
    static let glassStrong = Color("GlassStrong")
    /// ガラスのふち線・区切り線（color/glass-stroke）
    static let glassStroke = Color("GlassStroke")
    /// 背景の光・水色（color/glow-cyan）
    static let glowCyan = Color("GlowCyan")
    /// 背景の光・コーラル（color/glow-coral）
    static let glowCoral = Color("GlowCoral")
    /// 背景の光・乳白（color/glow-milk）
    static let glowMilk = Color("GlowMilk")
}

/// 変数ではなく、コンポーネントに直接入っているグラデーション。
enum AppGradient {
    /// Avatar（写真がないとき）
    static let avatar = LinearGradient(
        colors: [Color(hex: 0x5FA8D3), Color(hex: 0xE9E4DA)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// 自分のアイコン（ホーム右上）
    static let myAvatar = LinearGradient(
        colors: [Color(hex: 0xFF9B8E), Color(hex: 0xE9E4DA)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// Photo（写真が入るまでのダミー）
    static let photoPlaceholder = LinearGradient(
        colors: [Color(hex: 0x2E5A7A), Color(hex: 0xFF9B8E)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    /// FriendCard の写真の上に重ねる暗い膜（#16233A 35% → 70%）
    static let photoScrim = LinearGradient(
        colors: [Color(hex: 0x16233A).opacity(0.35), Color(hex: 0x16233A).opacity(0.70)],
        startPoint: .top, endPoint: .bottom
    )
}

extension Color {
    /// 確認ダイアログの後ろを暗くする膜（Figma: Dim。#0A1220 60%）
    static let dim = Color(hex: 0x0A1220, opacity: 0.6)

    /// 0xRRGGBB の形で色を作る。グラデーションなど、変数にない色だけに使う。
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
