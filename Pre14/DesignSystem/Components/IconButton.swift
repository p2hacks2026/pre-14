import SwiftUI

/// 丸いガラスのアイコンボタン 44×44（Figma: Button - Liquid Glass - Symbol）。
/// 戻る・閉じる・共有など、画面の上に置く操作に使う。状態は Default／Pressed／Disabled。
///
/// ```swift
/// IconButton(systemName: "square.and.arrow.up", label: "共有") { share() }
/// ```
struct IconButton: View {
    let systemName: String
    /// VoiceOver で読み上げる名前
    let label: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.4, weight: .semibold))
        }
        .buttonStyle(IconButtonStyle(size: size))
        .accessibilityLabel(label)
    }
}

/// 左上の「戻る」ボタン。押すと今の画面を閉じる（NavigationStack なら戻る、シートなら閉じる）。
///
/// ```swift
/// DismissButton()                       // 戻る（‹）
/// DismissButton(systemName: "xmark")    // 閉じる（×）
/// ```
struct DismissButton: View {
    var systemName: String = "chevron.left"
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        IconButton(systemName: systemName, label: systemName == "xmark" ? "閉じる" : "戻る") {
            dismiss()
        }
    }
}

private struct IconButtonStyle: ButtonStyle {
    let size: CGFloat
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.textMain)
            .frame(width: size, height: size)
            .glassSurface(in: Circle(), strong: configuration.isPressed)
            .opacity(isEnabled ? 1 : AppOpacity.disabled)
            .contentShape(Circle())
    }
}
