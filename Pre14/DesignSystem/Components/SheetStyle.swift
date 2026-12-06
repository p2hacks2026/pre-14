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
