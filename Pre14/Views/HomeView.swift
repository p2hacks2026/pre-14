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
                        Text("クリオネ")
                            .textStyle(.titleLarge)
                            .foregroundStyle(Color.textSub)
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
            MyView()
        }
        .fullScreenCover(isPresented: $showCamera) {
            HomeCameraFlow { friendID, image in
                friends.addPhoto(image, to: friendID, myUID: store.uid)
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
                            found: friend.found,
                            foundBy: friend.foundBy,
                            photo: friend.heroPhoto?.image.map { Image(uiImage: $0) }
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
                Task { @MainActor in friends.reload(myUID: uid) }
            }
        }
    }
}

// MARK: - カメラで撮る（16 → 17 → 17b）

/// ホームの「カメラで撮る」。カメラ（16）→ 写真の確認（17）→ 誰と撮った？（17b）。選んだら `onPicked` に渡して閉じる。
private struct HomeCameraFlow: View {
    let onPicked: (String, UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    private enum Step {
        case camera
        case confirm(UIImage)
        case pick(UIImage)
    }

    @State private var step = Step.camera
    @EnvironmentObject private var friends: FriendsStore

    /// 写真がまだない友達が1人でもいれば、「はじめまして」の枠を重ねて見せる。
    private var showsFrame: Bool { friends.friends.contains { $0.photos.isEmpty } }

    var body: some View {
        switch step {
        case .camera:
            MeetCameraView(
                caption: "友達と一緒に写真を撮ろう",
                showsFrame: showsFrame,
                allowsLibrary: false,
                onCaptured: { step = .confirm($0) },
                onClose: { dismiss() }
            )
        case .confirm(let image):
            PhotoConfirmView(
                image: image,
                showsFrame: showsFrame,
                bakesFrame: false,
                onRetake: { step = .camera },
                onDone: { step = .pick($0) }
            )
        case .pick(let image):
            FriendPickerView(
                onBack: { step = .confirm(image) },
                onPick: { friendID in
                    // 選んだ友達に写真がまだないときだけ、枠を焼き込む
                    let isFirst = friends.friend(id: friendID)?.photos.isEmpty ?? false
                    onPicked(friendID, showsFrame && isFirst ? image.withCameraFrame() : image)
                    dismiss()
                }
            )
        }
    }
}

/// 17b 誰と撮った？。友達を1人選ぶ。
private struct FriendPickerView: View {
    let onBack: () -> Void
    let onPick: (String) -> Void
    @EnvironmentObject private var friends: FriendsStore

    var body: some View {
        ZStack(alignment: .top) {
            Color.base.ignoresSafeArea()

            VStack(spacing: Spacing.s16) {
                ZStack {
                    Text("誰と撮った？")
                        .textStyle(.headline)
                        .foregroundStyle(Color.textMain)
                    HStack {
                        IconButton(systemName: AppIcon.back.symbolName, label: "戻る", action: onBack)
                        Spacer()
                    }
                }
                Text("一緒に写っている友達を選んでください")
                    .textStyle(.callout)
                    .foregroundStyle(Color.textMain)
                    .padding(.bottom, Spacing.s16)

                ScrollView {
                    VStack(spacing: Spacing.gap) {
                        ForEach(friends.friends) { friend in
                            Button { onPick(friend.id) } label: {
                                HStack(spacing: Spacing.s16) {
                                    Avatar(initial: friend.initial, size: 40)
                                    VStack(alignment: .leading, spacing: Spacing.s4) {
                                        Text(friend.name)
                                            .textStyle(.headline)
                                            .foregroundStyle(Color.textMain)
                                        Text("@\(friend.publicID)")
                                            .textStyle(.caption)
                                            .foregroundStyle(Color.textSub)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, Spacing.s16)
                                .frame(maxWidth: .infinity, minHeight: 76)
                                .glassCard()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.top, Spacing.s8)
        }
    }
}

#Preview {
    HomeView()
        .environmentObject(ProfileStore.preview)
        .environmentObject(FriendsStore.preview)
        .environmentObject(InviteCoordinator())
}
