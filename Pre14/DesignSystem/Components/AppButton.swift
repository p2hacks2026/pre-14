import SwiftUI

/// 文字のボタン（Figma: AppButton）。Primary は1画面に1つまで。
/// 状態は Default／Pressed／Disabled。Disabled は `.disabled(true)` で切り替える。
///
/// - `.primary`：アクセントの塗り。横いっぱい
/// - `.glass`：ガラスの塗り。横いっぱい
/// - `.outline`：Ver2 のアウトライン（白 14% の塗り＋アクセントの縁 1.5pt）。文字の幅に合わせる（「カメラで撮る」など）
struct AppButton: View {
    enum Style { case primary, glass, outline }

    let title: String
    var style: Style = .primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
        }
        .buttonStyle(AppButtonStyle(style: style))
    }
}

/// 小さいアウトラインのボタン（Figma: 「プロフィール ›」「一覧 ›」）。右に › がつく。
/// 見た目は小さいが、押せる範囲は高さ 44pt を確保する。
///
/// ```swift
/// SmallOutlineButton(title: "一覧") { showList = true }
/// ```
struct SmallOutlineButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.s4) {
                Text(title)
                Image(icon: .forward).iconStyle(.small)
            }
        }
        .buttonStyle(SmallOutlineButtonStyle())
    }
}

private struct AppButtonStyle: ButtonStyle {
    let style: AppButton.Style
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()
        configuration.label
            .textStyle(style == .outline ? .callout : .bodyEmphasis)
            .foregroundStyle(style == .primary ? Color.onAccent : Color.textMain)
            .frame(maxWidth: style == .outline ? nil : .infinity, minHeight: 50)
            .padding(.horizontal, style == .outline ? Spacing.s32 : Spacing.s24)
            .modifier(Background(style: style, pressed: configuration.isPressed, shape: shape))
            .opacity(isEnabled ? 1 : AppOpacity.disabled)
            .contentShape(shape)
    }

    private struct Background<S: InsettableShape>: ViewModifier {
        let style: AppButton.Style
        let pressed: Bool
        let shape: S

        func body(content: Content) -> some View {
            switch style {
            case .primary:
                content.background(pressed ? Color.accentPressed : Color.accent, in: shape)
            case .glass:
                content.glassSurface(in: shape, strong: pressed)
            case .outline:
                content.outlineSurface(in: shape, pressed: pressed)
            }
        }
    }
}

private struct SmallOutlineButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.callout)
            .foregroundStyle(Color.textMain)
            .padding(.horizontal, Spacing.s12)
            .padding(.vertical, Spacing.s4)
            .outlineSurface(in: Capsule(), pressed: configuration.isPressed)
            .opacity(isEnabled ? 1 : AppOpacity.disabled)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

private extension View {
    /// アウトラインのボタンの面：背景ぼかし＋白 14%（color/glass）＋アクセントの縁 1.5pt
    func outlineSurface<S: InsettableShape>(in shape: S, pressed: Bool) -> some View {
        self
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(pressed ? Color.glassStrong : Color.glass)
                }
            }
            .overlay(shape.strokeBorder(pressed ? Color.accentPressed : Color.accent, lineWidth: 1.5))
    }
}
