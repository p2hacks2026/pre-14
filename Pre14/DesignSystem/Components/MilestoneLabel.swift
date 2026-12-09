import SwiftUI

/// アルバムの節目ラベル（Figma: Milestone）。コーラルの点＋ラベル＋日付＋区切り線。
struct MilestoneLabel: View {
    let label: String
    let date: String

    var body: some View {
        HStack(spacing: Spacing.s8) {
            Circle().fill(Color.accent).frame(width: 8, height: 8)
            Text(label).textStyle(.label).foregroundStyle(Color.textMain)
            Text(date).textStyle(.number).foregroundStyle(Color.textSub)
            Rectangle().fill(Color.glassStroke).frame(height: 1)
        }
        .frame(height: 20)
    }
}
