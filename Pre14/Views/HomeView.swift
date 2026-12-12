import SwiftUI

/// 01 ホーム（Figma Prototype v2「01 ホーム（カードスタック）」）。
/// 上に自分のカード（→ My）、区切り線、「友達 N人」と友達カード（→ 友達との写真）、下に「カメラで撮る」。
struct HomeView: View {
    @EnvironmentObject private var store: ProfileStore
    @EnvironmentObject private var friends: FriendsStore
    @EnvironmentObject private var invites: InviteCoordinator
    @State private var path: [Route] = []
    @State private var showMy = false
    @State private var showCamera = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                AppBackground(glow: .home)

                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.s16) {
                        // アプリのロゴ。紺の地ごと1枚の画像なので、角を丸めて、ホームの上に置く。
                        Image("Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.md))
                            .accessibilityLabel("¡Charmicle!")
                            .padding(.bottom, Spacing.s8)

                        sectionLabel("自分")
                        myCard

                        Rectangle()
                            .fill(Color.glassStroke)
                            .frame(height: 1)
                            .padding(.vertical, Spacing.s4)

                        sectionLabel("友達　\(friends.friends.count)人")
                        friendCards
                    }
                    .padding(.horizontal, Spacing.screen)
                    .padding(.top, Spacing.s24)
                    .padding(.bottom, Spacing.s24)
                }
                .refreshable { reload() }
            }
            .safeAreaInset(edge: .bottom) {
                AppButton(title: "カメラで撮る", style: .outline) { showCamera = true }
                    .padding(.bottom, Spacing.s8)
                    .disabled(friends.friends.isEmpty)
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
            MyView { friendID, photoID in
                showMy = false
                path = [.album(friendID), .photo(friendID, photoID)]
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            PhotoWordFlow { friendID, image, word in
                friends.addPhoto(image, to: friendID, myUID: store.uid, word: word)
                path = [.album(friendID)]   // 足した写真が見えるように、友達との写真を開く
            }
        }
        .task { reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { reload() }
        }
        // 招待を受けて「友達と交換」を出し終えたら、その友達のプロフィールを開く
        .onChange(of: invites.openFriendID) { _, id in
            guard let id else { return }
            path = [.friendProfile(id)]
            invites.openFriendID = nil
        }
    }

    // MARK: 部品

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .textStyle(.label)
            .foregroundStyle(Color.textSub)
            .padding(.leading, Spacing.s4)
    }

    /// 自分のカード。！¡の数は、友達ごとの数の合計。
    private var myCard: some View {
        let profile = store.profile
        return Button { showMy = true } label: {
            MyCard(
                name: profile?.name ?? "",
                userID: profile?.publicID ?? "",
                found: friends.friends.reduce(0) { $0 + $1.found },
                foundBy: friends.friends.reduce(0) { $0 + $1.foundBy },
                avatar: store.icon.map { Image(uiImage: $0) }
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var friendCards: some View {
        if friends.friends.isEmpty {
            Text("友達はまだいません。Myの共有から、友達を招待しよう")
                .textStyle(.callout)
                .foregroundStyle(Color.textSub)
                .frame(maxWidth: .infinity, minHeight: 108)
                .glassCard()
        } else {
            VStack(spacing: Spacing.gap) {
                ForEach(friends.friends) { friend in
                    Button { path.append(.album(friend.id)) } label: {
                        FriendCard(
                            name: friend.name,
                            userID: friend.publicID,
                            found: friends.foundCount(of: friend),
                            foundBy: friends.foundByCount(of: friend),
                            photo: friend.heroPhoto?.image.map { Image(uiImage: $0) },
                            avatar: friends.icon(for: friend.id)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Firestoreから友達（アルバム）を読み直す。相手が招待を受けたあとに、こちらにも出てくる。
    private func reload() {
        store.withUID { result in
            if case .success(let uid) = result {
                Task { @MainActor in
                    friends.reload(myUID: uid)
                    for friend in friends.friends { friends.loadPhotos(friendID: friend.id, myUID: uid) }
                }
            }
        }
    }
}

// MARK: - カメラで撮る（16 → 17 → 17b）

#Preview {
    HomeView()
        .environmentObject(ProfileStore.preview)
        .environmentObject(FriendsStore.preview)
        .environmentObject(InviteCoordinator())
}
