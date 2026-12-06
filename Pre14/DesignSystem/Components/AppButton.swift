import SwiftUI

/// 文字のボタン（Figma: AppButton）。Primary は1画面に1つまで。
/// 状態は Default／Pressed／Disabled。Disabled は `.disabled(true)` で切り替える。
struct AppButton: View {
    enum Style { case primary, glass }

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

private struct AppButtonStyle: ButtonStyle {
    let style: AppButton.Style
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()
        configuration.label
            .textStyle(.bodyEmphasis)
            .foregroundStyle(style == .primary ? Color.onAccent : Color.textMain)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, Spacing.s24)
            .modifier(Background(style: style, pressed: configuration.isPressed, shape: shape))
            .opacity(isEnabled ? 1 : AppOpacity.disabled)
            .contentShape(shape)
    }

    private struct Background<S: Shape>: ViewModifier {
        let style: AppButton.Style
        let pressed: Bool
        let shape: S

        func body(content: Content) -> some View {
            switch style {
            case .primary:
                content.background(pressed ? Color.accentPressed : Color.accent, in: shape)
            case .glass:
                content.glassSurface(in: shape, strong: pressed)
            }
        }
    }
}
