import SwiftUI

/// 01 ホーム（友達一覧）。友達を押すとアルバムへ、右上のアイコンでMyを開く。
struct HomeView: View {
    @EnvironmentObject private var store: ProfileStore
    @EnvironmentObject private var friends: FriendsStore
    @EnvironmentObject private var invites: InviteCoordinator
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
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        folder(found: true)
                        folder(found: false)
                        friendChips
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
                case .goodPoints(let found):
                    GoodPointsListView(initialFound: found, path: $path)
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
                    path = [.goodPoints(true)]   // 送ったいいところが見えるように、「見つけた」を開く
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
            path = [.friendProfile(id)]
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

    private var totalGoodPoints: Int { friends.friends.reduce(0) { $0 + $1.photos.count } }

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("クリオネ")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text("友達 \(friends.friends.count)人・いいところ \(totalGoodPoints)こ")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.appTextSub)
            }
            Spacer()
            addMenu
                .padding(.top, 6)
            Button { showMy = true } label: {
                AvatarView(initial: store.profile?.initial ?? "", colors: (0xFF9B8E, 0xE9E4DA), size: 48, image: store.icon)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
    }

    /// 「＋」: だれのいいところを見つけるか選ぶ。友達がいなければ、Myを開いて友達を招待する。
    @ViewBuilder
    private var addMenu: some View {
        if friends.friends.isEmpty {
            GlassCircleButton(systemName: "plus", size: 48) { showMy = true }
        } else {
            Menu {
                Section("いいところを見つける") {
                    ForEach(friends.friends) { friend in
                        Button(friend.name) { startAddPhoto(friend.id) }
                    }
                }
                Button("友達を招待") { showMy = true }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.appText)
                    .frame(width: 48, height: 48)
                    .glassBackground(Circle())
            }
        }
    }

    // MARK: 見つけた／見つけられた

    private func folder(found: Bool) -> some View {
        let photos = friends.friends.flatMap { found ? $0.foundPhotos : $0.foundByFriendPhotos }
            .sorted { $0.takenAt > $1.takenAt }
        return Button { path.append(.goodPoints(found)) } label: {
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(found ? "見つけた" : "見つけられた")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color.appText)
                    Text(found ? "あなたが見つけた、\n友達のいいところ" : "友達が見つけた、\nあなたのいいところ")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.appTextSub)
                    Spacer(minLength: 0)
                    Text("\(photos.count)枚")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color.appText)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(20)

                stack(photos)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.appTextSub)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(20)
            }
            .frame(height: 210)
            .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
            .clipShape(RoundedRectangle(cornerRadius: Radius.card))
            .contentShape(RoundedRectangle(cornerRadius: Radius.card))
        }
        .buttonStyle(.plain)
    }

    /// 写真を3枚、少しずつずらして重ねる。
    private func stack(_ photos: [AlbumPhoto]) -> some View {
        let sample = Array(photos.prefix(3))
        let placeholder = AlbumPhoto(id: "placeholder", colors: GradientPair(from: 0x2E5A7A, to: 0xFF9B8E), takenAt: Date())
        let layout: [(CGFloat, CGFloat, Double)] = [(-26, 40, -8), (28, -22, 0), (62, 34, 8)]
        return ZStack {
            ForEach(0..<3, id: \.self) { index in
                let photo = index < sample.count ? sample[index] : placeholder
                PhotoFill(photo: photo)
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.white, lineWidth: 2))
                    .rotationEffect(.degrees(layout[index].2))
                    .offset(x: layout[index].0, y: layout[index].1)
            }
        }
        .frame(width: 150)
        .padding(.trailing, 4)
    }

    // MARK: 友達

    private var friendChips: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("友達")
                .font(.system(size: 13))
                .foregroundStyle(Color.appTextSub)
            if friends.friends.isEmpty {
                Text("右上の＋から、友達を招待しよう")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.appTextSub)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(friends.friends) { friend in
                            Button { path.append(.friendProfile(friend.id)) } label: {
                                HStack(spacing: 8) {
                                    AvatarView(initial: friend.initial, colors: (friend.colors.from, 0xE9E4DA), size: 32)
                                    Text(friend.name)
                                        .font(.system(size: 14))
                                        .foregroundStyle(Color.appText)
                                }
                                .padding(.leading, 6)
                                .padding(.trailing, 14)
                                .padding(.vertical, 6)
                                .glassBackground(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    HomeView()
        .environmentObject(ProfileStore.preview)
        .environmentObject(FriendsStore.preview)
        .environmentObject(InviteCoordinator())
}
