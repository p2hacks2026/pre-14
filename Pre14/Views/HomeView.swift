import SwiftUI

/// 見せ方の案（Figma「案：ホームの見せ方」）。決まるまで切り替えて見比べる。
enum HomeStyle: String, CaseIterable, Identifiable {
    case b   // 案B: 正方形カードのグリッド
    case c   // 案C: 横長カードのリスト

    var id: String { rawValue }
    var label: String { self == .b ? "B案" : "C案" }
}

/// 01 ホーム（友達一覧）。見た目のみ（データは仮）。
struct HomeView: View {
    @EnvironmentObject private var store: ProfileStore
    @AppStorage("homeStyle") private var style: HomeStyle = .b
    @State private var showMy = false
    private let friends = HomeFriend.samples

    var body: some View {
        ZStack {
            ScreenBackground(glows: GlowPreset.home)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    switch style {
                    case .b: gridB
                    case .c: listC
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showMy) {
            MyView()
        }
    }

    // MARK: ヘッダー

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("クリオネ")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text("友達 \(friends.count)人")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.appTextSub)
            }
            Spacer()
            styleSwitcher
                .padding(.top, 10)
            Button { showMy = true } label: {
                AvatarView(initial: store.profile?.initial ?? "", colors: (0xFF9B8E, 0xE9E4DA), size: 48)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
    }

    /// デザイン案の切り替え（見比べ用。案が決まったら削除する）。
    private var styleSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(HomeStyle.allCases) { option in
                Button { style = option } label: {
                    Text(option.label)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(style == option ? Color.appBase : Color.appText)
                        .frame(width: 40, height: 28)
                        .background(style == option ? Color.appText : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .glassBackground(Capsule())
    }

    // MARK: 案B（正方形カードのグリッド）

    private var gridB: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(friends) { friend in
                SquareCardView(friend: friend)
            }
        }
    }

    // MARK: 案C（横長カードのリスト）

    private var listC: some View {
        VStack(spacing: 16) {
            ForEach(friends) { friend in
                RowCardView(friend: friend)
            }
        }
    }
}

// MARK: - カード

/// 案B: 正方形の友達カード。
private struct SquareCardView: View {
    let friend: HomeFriend

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            figmaGradient(friend.colors.0, friend.colors.1)
            LinearGradient(colors: [Color.appBase.opacity(0.1), Color.appBase.opacity(0.65)], startPoint: .top, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 2) {
                Text(friend.name)
                    .font(.system(size: 20, weight: .bold))
                Text(friend.subtitle)
                    .font(.system(size: 11))
                    .opacity(0.85)
            }
            .foregroundStyle(Color.appText)
            .padding(.leading, 13)
            .padding(.bottom, 16)
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay(alignment: .topTrailing) {
            AddPhotoButton(size: 40).padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Radius.card).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
    }
}

/// 案C: 横長の友達カード。
private struct RowCardView: View {
    let friend: HomeFriend

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 16)
                .fill(figmaGradient(friend.colors.0, friend.colors.1))
                .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 4) {
                Text(friend.name)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text(friend.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.appTextSub)
            }
            Spacer(minLength: 0)
            AddPhotoButton(size: 44)
        }
        .padding(12)
        .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// 「＋」ボタン（写真を追加）。動作は未実装。
private struct AddPhotoButton: View {
    let size: CGFloat

    var body: some View {
        // TODO: 写真の追加（別タスク）
        GlassCircleButton(systemName: "plus", size: size) {}
    }
}

// MARK: - 仮データ

struct HomeFriend: Identifiable {
    let id = UUID()
    let name: String
    let subtitle: String
    /// カードの色（Figmaのグラデーション。写真が入るまでの仮）
    let colors: (UInt32, UInt32)

    static let samples: [HomeFriend] = [
        HomeFriend(name: "さよ", subtitle: "出会って42日・写真12枚", colors: (0x2E5A7A, 0xFF9B8E)),
        HomeFriend(name: "ゆい", subtitle: "出会って18日・写真5枚", colors: (0x7C5A8F, 0xFF6B5E)),
        HomeFriend(name: "たく", subtitle: "出会って3日・写真2枚", colors: (0x1F3B57, 0x5FA8D3)),
    ]
}

#Preview {
    HomeView().environmentObject(ProfileStore.preview)
}
