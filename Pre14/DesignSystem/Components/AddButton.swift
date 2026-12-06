import SwiftUI

/// ＋ボタン 44×44（Figma: AddButton）。状態は Default／Pressed／Disabled。
struct AddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .semibold))
        }
        .buttonStyle(AddButtonStyle())
        .accessibilityLabel("追加")
    }
}

private struct AddButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.textMain)
            .frame(width: 44, height: 44)
            .glassSurface(in: Circle(), strong: configuration.isPressed)
            .opacity(isEnabled ? 1 : AppOpacity.disabled)
            .contentShape(Circle())
    }
}
