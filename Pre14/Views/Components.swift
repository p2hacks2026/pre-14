import SwiftUI

// MARK: - ガラス風の見た目

extension View {
    /// Figmaの「backdrop-blur 10 + color/glass + color/glass-stroke の1pt枠」。
    func glassBackground<S: InsettableShape>(_ shape: S, lineWidth: CGFloat = 1) -> some View {
        background(shape.fill(.ultraThinMaterial).overlay(shape.fill(Color.appGlass)))
            .overlay(shape.strokeBorder(Color.appGlassStroke, lineWidth: lineWidth))
    }
}

/// 丸いガラスのアイコンボタン（Figma: Button - Liquid Glass - Symbol）。
struct GlassCircleButton: View {
    let systemName: String
    var size: CGFloat = 44
    var tint: Color = .appText
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.45, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .glassBackground(Circle())
        }
        .buttonStyle(.plain)
    }
}

/// 角丸ピルのガラスボタン（Figma: Button - Liquid Glass - Text）。
struct GlassPillButton: View {
    let title: String
    var height: CGFloat = 50
    var fontSize: CGFloat = 17
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundStyle(Color.appText)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .glassBackground(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - アバター

struct AvatarView: View {
    let initial: String
    let colors: (UInt32, UInt32)
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(figmaGradient(colors.0, colors.1))
            .frame(width: size, height: size)
            .overlay(
                Text(initial)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(Color.appBase)
            )
            .overlay(Circle().strokeBorder(Color.appGlassStroke, lineWidth: 1.5))
    }
}

// MARK: - 背景の光

struct GlowSpec {
    let color: Color
    let size: CGFloat
    /// 402×874 のデザイン上の左上座標。
    let x: CGFloat
    let y: CGFloat
}

/// Figma画面ごとの Glow ×3 の配置。Figmaの inset(-25% など)を含めた見た目のサイズ・位置にしてある。
enum GlowPreset {
    static let home: [GlowSpec] = [
        GlowSpec(color: .glowCyan, size: 480, x: -200, y: 180),
        GlowSpec(color: .glowCoral, size: 460, x: 120, y: 480),
        GlowSpec(color: .glowMilk, size: 420, x: 10, y: -170),
    ]
    static let onboarding: [GlowSpec] = [
        GlowSpec(color: .glowCyan, size: 480, x: -180, y: 20),
        GlowSpec(color: .glowCoral, size: 480, x: 120, y: 480),
        GlowSpec(color: .glowMilk, size: 400, x: 70, y: -180),
    ]
    static let my: [GlowSpec] = [
        GlowSpec(color: .glowCyan, size: 460, x: 140, y: -160),
        GlowSpec(color: .glowCoral, size: 480, x: -220, y: 440),
        GlowSpec(color: .glowMilk, size: 400, x: 100, y: 620),
    ]
}

/// FigmaのGlowはSVG素材だが取得できなかったため、色の変数を使ったRadialGradientで近似している。
struct GlowBackground: View {
    let glows: [GlowSpec]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(glows.indices, id: \.self) { index in
                let glow = glows[index]
                Circle()
                    .fill(RadialGradient(colors: [glow.color, glow.color.opacity(0)], center: .center, startRadius: 0, endRadius: glow.size / 2))
                    .frame(width: glow.size, height: glow.size)
                    .offset(x: glow.x, y: glow.y)
            }
        }
        // 子のサイズで位置がずれないよう、画面いっぱいの枠の左上に固定する
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}

/// 全画面共通の背景（ベース色 + 光）。
struct ScreenBackground: View {
    let glows: [GlowSpec]

    var body: some View {
        ZStack {
            Color.appBase.ignoresSafeArea()
            GlowBackground(glows: glows)
        }
    }
}
