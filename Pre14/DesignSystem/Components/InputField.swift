import SwiftUI

/// ラベル付き入力欄、高さ48（Figma: InputField）。状態は Default／Focused／Disabled。
struct InputField: View {
    let label: String
    var placeholder: String = ""
    @Binding var text: String
    @FocusState private var isFocused: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s8) {
            Text(label)
                .textStyle(.label)
                .foregroundStyle(Color.textSub)
            TextField(
                "",
                text: $text,
                prompt: Text(placeholder).foregroundStyle(Color.textSub)
            )
            .textStyle(.body)
            .foregroundStyle(Color.textMain)
            .focused($isFocused)
            .padding(.horizontal, Spacing.s16)
            .frame(height: 48)
            .background(Color.glass, in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md)
                    .stroke(isFocused ? Color.accent : Color.glassStroke, lineWidth: isFocused ? 1.5 : 1)
            )
        }
        .opacity(isEnabled ? 1 : AppOpacity.disabled)
    }
}
