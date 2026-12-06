import SwiftUI

/// 見せ方の案（Figma「案：ホームの見せ方」）。決まるまで切り替えて見比べる。
enum HomeStyle: String, CaseIterable, Identifiable {
    case b   // 案B: 正方形カードのグリッド
    case c   // 案C: 横長カードのリスト

    var id: String { rawValue }
    var label: String { self == .b ? "B案" : "C案" }
}

/// 01 ホーム（友達一覧）。友達を押すとアルバムへ、右上のアイコンでMyを開く。
struct HomeView: View {
    @EnvironmentObject private var store: ProfileStore
    @EnvironmentObject private var friends: FriendsStore
    @EnvironmentObject private var invites: InviteCoordinator
    @AppStorage("homeStyle") private var style: HomeStyle = .b
    @State private var path: [Route] = []
    @State private var showMy = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack(path: $path) {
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
                .refreshable { reload() }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .album(let id):
                    AlbumView(friendID: id, path: $path)
                case .photo(let friendID, let photoID):
                    PhotoDetailView(friendID: friendID, photoID: photoID)
                case .friendProfile(let id):
                    FriendProfileView(friendID: id) { path.removeAll() }
                }
            }
        }
        .sheet(isPresented: $showMy) {
            MyView()
        }
        .task { reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reload() }
        }
        // 招待を受けて、はじめましての写真を送り終えたら、そのアルバムを開く
        .onChange(of: invites.openAlbumID) { _, id in
            guard let id else { return }
            path = [.album(id)]
            invites.openAlbumID = nil
        }
    }

    /// Firestoreから友達（アルバム）を読み直す。相手が招待を受けたあとに、こちらにも出てくる。
    private func reload() {
        store.withUID { result in
            if case .success(let uid) = result {
                Task { @MainActor in friends.reload(myUID: uid) }
            }
        }
    }

    // MARK: ヘッダー

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("クリオネ")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text("友達 \(friends.friends.count)人")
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
            ForEach(friends.friends) { friend in
                SquareCardView(friend: friend)
                    .onTapGesture { path.append(.album(friend.id)) }
            }
        }
    }

    // MARK: 案C（横長カードのリスト）

    private var listC: some View {
        VStack(spacing: 16) {
            ForEach(friends.friends) { friend in
                RowCardView(friend: friend)
                    .onTapGesture { path.append(.album(friend.id)) }
            }
        }
    }
}

// MARK: - カード

/// 案B: 正方形の友達カード。
private struct SquareCardView: View {
    let friend: Friend

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let photo = friend.heroPhoto, photo.image != nil {
                PhotoFill(photo: photo)
            } else {
                figmaGradient(friend.colors)
            }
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
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// 案C: 横長の友達カード。
private struct RowCardView: View {
    let friend: Friend

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 16)
                .fill(figmaGradient(friend.colors))
                .overlay {
                    if let photo = friend.heroPhoto, photo.image != nil { PhotoFill(photo: photo) }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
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
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// 「＋」ボタン（写真を追加）。写真を足す流れ（Figma 15〜18）は、別のタスク。
private struct AddPhotoButton: View {
    let size: CGFloat

    var body: some View {
        // TODO: 写真を足す流れ
        GlassCircleButton(systemName: "plus", size: size) {}
    }
}

#Preview {
    HomeView()
        .environmentObject(ProfileStore.preview)
        .environmentObject(FriendsStore.preview)
        .environmentObject(InviteCoordinator())
}
