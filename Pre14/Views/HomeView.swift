import SwiftUI

/// ホーム（友達一覧）。Figma「01 ホーム」。見た目のみ（データは仮）。
struct HomeView: View {
    private let friends = HomeFriend.samples

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.appBase.ignoresSafeArea()
            GlowBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    ForEach(friends) { friend in
                        FriendCardView(friend: friend)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("クリオネ")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text("友達 \(friends.count)人")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.appTextSub)
            }
            Spacer()
            AvatarView(initial: "な", colors: (0xFF9B8E, 0xE9E4DA), size: 48)
                .padding(.top, 6)
        }
    }
}

// MARK: - 背景の光（Figmaの Glow ×3）

/// FigmaのGlowはSVG素材だが取得できなかったため、色の変数を使ったRadialGradientで近似している。
private struct GlowBackground: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            glow(.glowCyan, size: 480, x: -200, y: 180)   // 左・中段
            glow(.glowCoral, size: 460, x: 120, y: 480)   // 右・下
            glow(.glowMilk, size: 420, x: 10, y: -170)    // 上
        }
        // 子のサイズ（480など）で位置がずれないよう、画面いっぱいの枠の左上に固定する
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }

    /// x, y は 402×874 のデザイン上の左上座標。
    private func glow(_ color: Color, size: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
            .offset(x: x, y: y)
    }
}

// MARK: - 友達カード

struct FriendCardView: View {
    let friend: HomeFriend

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                AvatarView(initial: friend.initial, colors: friend.avatarColors, size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(friend.name)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Color.appText)
                    Text(friend.subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.appTextSub)
                }
            }

            HStack(spacing: 8) {
                ForEach(friend.photoColors.indices, id: \.self) { index in
                    let colors = friend.photoColors[index]
                    RoundedRectangle(cornerRadius: Radius.photo)
                        .fill(figmaGradient(colors.0, colors.1))
                        .frame(width: 64, height: 64)
                }
                Spacer(minLength: 0)
                AddPhotoButton()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Radius.card)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: Radius.card).fill(Color.appGlass))
        )
        .overlay(RoundedRectangle(cornerRadius: Radius.card).stroke(Color.appGlassStroke, lineWidth: 1))
    }
}

// MARK: - 部品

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
                    .font(.system(size: size / 2, weight: .bold))
                    .foregroundStyle(Color.appBase)
            )
            .overlay(Circle().stroke(Color.appGlassStroke, lineWidth: 1.5))
    }
}

/// 「＋」ボタン（写真を追加）。動作は未実装。
private struct AddPhotoButton: View {
    var body: some View {
        Button {
            // TODO: 写真の追加（別タスク）
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(Color.appGlassStroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 仮データ

struct HomeFriend: Identifiable {
    let id = UUID()
    let name: String
    let initial: String
    let subtitle: String
    let avatarColors: (UInt32, UInt32)
    let photoColors: [(UInt32, UInt32)]

    static let samples: [HomeFriend] = [
        HomeFriend(
            name: "さよ", initial: "さ", subtitle: "出会って42日・写真12枚",
            avatarColors: (0x5FA8D3, 0xE9E4DA),
            photoColors: [(0x2E5A7A, 0xFF9B8E), (0x3B6E8F, 0xE9E4DA), (0x1F3B57, 0x5FA8D3)]
        ),
        HomeFriend(
            name: "ゆい", initial: "ゆ", subtitle: "出会って18日・写真5枚",
            avatarColors: (0xFF9B8E, 0xE9E4DA),
            photoColors: [(0x7C5A8F, 0xFF6B5E), (0x4A7F8C, 0xF4EFE6), (0x2B4466, 0xC9A27A)]
        ),
        HomeFriend(
            name: "たく", initial: "た", subtitle: "出会って3日・写真2枚",
            avatarColors: (0x7C8FD6, 0x5FA8D3),
            photoColors: [(0x2E5A7A, 0xFF9B8E), (0x3B6E8F, 0xE9E4DA), (0x1F3B57, 0x5FA8D3)]
        ),
    ]
}

#Preview {
    HomeView()
}
