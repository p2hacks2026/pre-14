import SwiftUI

/// ラベル付き入力欄、高さ48（Figma: InputField）。状態は Default／Focused／Disabled。
///
/// `maxLength` を渡すと、右に「4/12」の文字数カウンターを出し、それより長くは入らない
/// （Figma: 写真の確認の Comment input。いいところは 12 文字まで・仮）。
/// ラベルが空なら出さない。
///
/// ```swift
/// InputField(label: "名前", text: $name)
/// InputField(label: "", placeholder: "相手のいいところ", text: $word, maxLength: 12)
/// ```
struct InputField: View {
    let label: String
    var placeholder: String = ""
    @Binding var text: String
    /// 文字数の上限。nil なら上限なし・カウンターなし
    var maxLength: Int? = nil
    @FocusState private var isFocused: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s8) {
            if !label.isEmpty {
                Text(label)
                    .textStyle(.label)
                    .foregroundStyle(Color.textSub)
            }
            HStack(spacing: Spacing.s8) {
                TextField(
                    "",
                    text: $text,
                    prompt: Text(placeholder).foregroundStyle(Color.textSub)
                )
                .textStyle(.body)
                .foregroundStyle(Color.textMain)
                .focused($isFocused)
                if let maxLength {
                    Text("\(text.count)/\(maxLength)")
                        .textStyle(.callout)
                        .monospacedDigit()
                        .foregroundStyle(Color.textSub)
                        .accessibilityLabel("\(maxLength)文字中\(text.count)文字")
                }
            }
            .padding(.horizontal, Spacing.s16)
            .frame(height: 48)
            .background(Color.glass, in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md)
                    .stroke(isFocused ? Color.accent : Color.glassStroke, lineWidth: isFocused ? 1.5 : 1)
            )
        }
        .opacity(isEnabled ? 1 : AppOpacity.disabled)
        .onChange(of: text) { _, newValue in
            if let maxLength, newValue.count > maxLength {
                text = String(newValue.prefix(maxLength))
            }
        }
    }
}
