import SwiftUI

/// 友達一覧の見せ方（Figma「01 ホーム（リスト）」「02 ホーム（グリッド）」）。
enum HomeStyle: String, CaseIterable, Identifiable {
    case list   // 横長カードのリスト
    case grid   // 正方形カードのグリッド

    var id: String { rawValue }
    var label: String { self == .list ? "リスト" : "グリッド" }
}

/// 01 ホーム（友達一覧）。友達を押すとアルバムへ、右上のアイコンでMyを開く。
struct HomeView: View {
    @EnvironmentObject private var store: ProfileStore
    @EnvironmentObject private var friends: FriendsStore
    @EnvironmentObject private var invites: InviteCoordinator
    @AppStorage("homeStyle") private var style: HomeStyle = .list
    @State private var path: [Route] = []
    @State private var showMy = false
    /// ＋を押した友達（写真を足す先）。
    @State private var addTargetID: String?
    @State private var showAddPhoto = false
    /// 撮った写真。ひと言を書いて送るまで、ここに持っておく。
    @State private var pendingImage: UIImage?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                ScreenBackground(glows: GlowPreset.home)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        styleSwitcher
                        switch style {
                        case .list: listView
                        case .grid: gridView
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
        .photoSourceFlow(isPresented: $showAddPhoto, title: "いいところを見つけた！", cameraCaption: "友達のいいところを撮ろう") { image in
            pendingImage = image
        }
        .sheet(isPresented: Binding(get: { pendingImage != nil }, set: { if !$0 { pendingImage = nil } })) {
            if let image = pendingImage, let id = addTargetID {
                GoodPointComposerView(friendName: friends.friend(id: id)?.name ?? "友達", image: image) { caption in
                    friends.addPhoto(image, caption: caption, to: id, myUID: store.uid)
                    addTargetID = nil
                    path = [.album(id)]   // 送った写真が見えるように、その友達の一覧を開く
                }
                .presentationDetents([.height(420)])
                .appSheetStyle()
            }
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

    private func startAddPhoto(_ friendID: String) {
        addTargetID = friendID
        showAddPhoto = true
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
                Text("友達 \(friends.friends.count)人・いいところ \(friends.friends.reduce(0) { $0 + $1.photos.count })こ")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.appTextSub)
            }
            Spacer()
            Button { showMy = true } label: {
                AvatarView(initial: store.profile?.initial ?? "", colors: (0xFF9B8E, 0xE9E4DA), size: 48, image: store.icon)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
    }

    /// 表示の切り替え（Figma: 表示切り替え）。選んだほうを、画面を閉じても覚えておく。
    private var styleSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(HomeStyle.allCases) { option in
                Button { style = option } label: {
                    Text(option.label)
                        .font(.system(size: 12, weight: style == option ? .bold : .medium))
                        .foregroundStyle(style == option ? Color.appBase : Color.appText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(style == option ? Color.appText : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .glassBackground(Capsule())
    }

    // MARK: グリッド（正方形カード）

    private var gridView: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(friends.friends) { friend in
                SquareCardView(friend: friend) { startAddPhoto(friend.id) }
                    .onTapGesture { path.append(.album(friend.id)) }
            }
        }
    }

    // MARK: リスト（横長カード）

    private var listView: some View {
        VStack(spacing: 16) {
            ForEach(friends.friends) { friend in
                RowCardView(friend: friend) { startAddPhoto(friend.id) }
                    .onTapGesture { path.append(.album(friend.id)) }
            }
        }
    }
}

// MARK: - カード

/// グリッドの正方形の友達カード。
private struct SquareCardView: View {
    let friend: Friend
    let onAddPhoto: () -> Void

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
            AddPhotoButton(size: 40, action: onAddPhoto).padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Radius.card).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// リストの横長の友達カード。
private struct RowCardView: View {
    let friend: Friend
    let onAddPhoto: () -> Void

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
            AddPhotoButton(size: 44, action: onAddPhoto)
        }
        .padding(12)
        .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// 「＋」ボタン（写真を追加）。押すと、写真を足す流れ（Figma 15〜18）を始める。
private struct AddPhotoButton: View {
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        GlassCircleButton(systemName: "plus", size: size, action: action)
    }
}

#Preview {
    HomeView()
        .environmentObject(ProfileStore.preview)
        .environmentObject(FriendsStore.preview)
        .environmentObject(InviteCoordinator())
}
