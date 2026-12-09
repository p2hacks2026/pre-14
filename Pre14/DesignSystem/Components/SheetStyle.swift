import SwiftUI

extension View {
    /// 下から出るシートの見た目（Figma: 通知までの日数 など）。`.sheet { ... }` の中身につける。
    ///
    /// ```swift
    /// .sheet(isPresented: $showReminder) {
    ///     ReminderSheet().appSheet()
    /// }
    /// ```
    func appSheet() -> some View {
        self
            .presentationBackground(Color.base)
            .presentationCornerRadius(Radius.card)
            .presentationDragIndicator(.visible)
    }
}

// MARK: - 確認ダイアログ（Figma「26 写真を削除の確認」「27 友達を削除の確認」）

extension View {
    /// 画面の真ん中に出す確認ダイアログ。後ろを暗くし、「削除」（赤）と「キャンセル」を縦に並べる。
    /// 暗い部分を押すと閉じる。「削除」を押すと閉じて `onConfirm` を呼ぶ。
    ///
    /// ```swift
    /// .appConfirmDialog(
    ///     isPresented: $showDelete,
    ///     title: "この写真を削除しますか？",
    ///     message: "この写真と、そのコメントが削除されます。元には戻せません。"
    /// ) { delete() }
    /// ```
    func appConfirmDialog(
        isPresented: Binding<Bool>,
        title: String,
        message: String,
        confirmTitle: String = "削除",
        cancelTitle: String = "キャンセル",
        onConfirm: @escaping () -> Void
    ) -> some View {
        overlay {
            if isPresented.wrappedValue {
                ConfirmDialog(
                    title: title,
                    message: message,
                    confirmTitle: confirmTitle,
                    cancelTitle: cancelTitle,
                    onConfirm: {
                        isPresented.wrappedValue = false
                        onConfirm()
                    },
                    onCancel: { isPresented.wrappedValue = false }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: isPresented.wrappedValue)
    }
}

private struct ConfirmDialog: View {
    let title: String
    let message: String
    let confirmTitle: String
    let cancelTitle: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.dim
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.s12) {
                Text(title)
                    .textStyle(.headline)
                    .foregroundStyle(Color.textMain)
                Text(message)
                    .textStyle(.callout)
                    .foregroundStyle(Color.textSub)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, Spacing.s4)
                Button(confirmTitle, action: onConfirm)
                    .buttonStyle(ConfirmDialogButtonStyle(isDestructive: true))
                Button(cancelTitle, action: onCancel)
                    .buttonStyle(ConfirmDialogButtonStyle(isDestructive: false))
            }
            .padding(.horizontal, Spacing.s20)
            .padding(.top, Spacing.s24)
            .padding(.bottom, Spacing.s20)
            .frame(width: 300)
            .background(Color.base, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(Color.glassStroke, lineWidth: 1)
            )
            .accessibilityAddTraits(.isModal)
        }
    }
}

/// ダイアログのボタン。「削除」は赤い文字、「キャンセル」はアクセントの縁。
private struct ConfirmDialogButtonStyle: ButtonStyle {
    let isDestructive: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule()
        configuration.label
            .textStyle(.bodyEmphasis)
            .foregroundStyle(isDestructive ? Color.danger : Color.textMain)
            .frame(maxWidth: .infinity, minHeight: 50)
            .glassSurface(in: shape, strong: configuration.isPressed)
            .overlay {
                if !isDestructive {
                    shape.strokeBorder(configuration.isPressed ? Color.accentPressed : Color.accent, lineWidth: 1.5)
                }
            }
            .contentShape(shape)
    }
}
