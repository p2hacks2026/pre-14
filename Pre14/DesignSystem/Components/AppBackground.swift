import SwiftUI

/// 画面の背景（Figma の各画面の Base ＋ Glow ×3）。画面のいちばん下に敷く。
///
/// ```swift
/// ZStack {
///     AppBackground(glow: .home)
///     // 画面の中身
/// }
/// ```
struct AppBackground: View {
    var glow: GlowLayout = .home

    var body: some View {
        ZStack {
            Color.base
            // 光の円は画面より大きい。親の大きさを変えないよう Color.clear の上に重ねる
            Color.clear
                .overlay(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        ForEach(glow.spots.indices, id: \.self) { index in
                            let spot = glow.spots[index]
                            Circle()
                                .fill(RadialGradient(
                                    colors: [spot.color, spot.color.opacity(0)],
                                    center: .center, startRadius: 0, endRadius: spot.size / 2
                                ))
                                .frame(width: spot.size, height: spot.size)
                                .offset(x: spot.x, y: spot.y)
                        }
                    }
                }
                .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 背景の光の並べ方。Figma の画面ごとの Glow の位置（402×874 の画面での左上の座標）。
/// 色は color/glow-cyan・glow-coral・glow-milk を使うので、Light／Dark で濃さが変わる。
enum GlowLayout {
    /// ホーム・アルバム・写真の詳細
    case home
    /// はじめての設定・カメラ
    case onboarding
    /// My・友達のプロフィール
    case profile

    struct Spot {
        let color: Color
        let size: CGFloat
        let x: CGFloat
        let y: CGFloat
    }

    var spots: [Spot] {
        switch self {
        case .home: [
            Spot(color: .glowCyan, size: 480, x: -200, y: 180),
            Spot(color: .glowCoral, size: 460, x: 120, y: 480),
            Spot(color: .glowMilk, size: 420, x: 10, y: -170),
        ]
        case .onboarding: [
            Spot(color: .glowCyan, size: 480, x: -180, y: 20),
            Spot(color: .glowCoral, size: 480, x: 120, y: 480),
            Spot(color: .glowMilk, size: 400, x: 70, y: -180),
        ]
        case .profile: [
            Spot(color: .glowCyan, size: 460, x: 140, y: -160),
            Spot(color: .glowCoral, size: 480, x: -220, y: 440),
            Spot(color: .glowMilk, size: 400, x: 100, y: 620),
        ]
        }
    }
}
