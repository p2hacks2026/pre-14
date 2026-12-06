import SwiftUI

/// トークンの見本。Xcode のプレビューで Light／Dark を見比べるためのもので、アプリの画面には出さない。
struct DesignTokensPreview: View {
    private let colors: [(String, Color)] = [
        ("base", .base), ("milk", .milk), ("accent", .accent),
        ("accentPressed", .accentPressed), ("onAccent", .onAccent), ("danger", .danger),
        ("textMain", .textMain), ("textSub", .textSub), ("onPhoto", .onPhoto),
        ("glass", .glass), ("glassStrong", .glassStrong), ("glassStroke", .glassStroke),
        ("glowCyan", .glowCyan), ("glowCoral", .glowCoral), ("glowMilk", .glowMilk),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.s24) {
                Text("色").textStyle(.titleMedium)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: Spacing.gap)], spacing: Spacing.gap) {
                    ForEach(colors, id: \.0) { name, color in
                        VStack(alignment: .leading, spacing: Spacing.s4) {
                            RoundedRectangle(cornerRadius: Radius.photo)
                                .fill(color)
                                .overlay(RoundedRectangle(cornerRadius: Radius.photo).stroke(Color.glassStroke))
                                .frame(height: 56)
                            Text(name).textStyle(.caption).foregroundStyle(Color.textSub)
                        }
                    }
                }

                Text("文字").textStyle(.titleMedium)
                VStack(alignment: .leading, spacing: Spacing.s8) {
                    ForEach(AppTextStyle.allCases, id: \.self) { style in
                        Text("出会って1か月の思い出 \(String(describing: style))")
                            .textStyle(style)
                    }
                }
            }
            .foregroundStyle(Color.textMain)
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.s24)
        }
        .background(Color.base)
    }
}

#Preview("Dark") {
    DesignTokensPreview().preferredColorScheme(.dark)
}

#Preview("Light") {
    DesignTokensPreview().preferredColorScheme(.light)
}
