import SwiftUI

/// 最初に表示する画面。はじめての設定が終わっていなければ設定へ、終わっていればホームへ。
/// AirDropで届いた招待リンク（pre14://invite?token=...）も、ここで受け取る。
struct ContentView: View {
    @StateObject private var store = ProfileStore()
    @StateObject private var friends = FriendsStore()
    @StateObject private var invites = InviteCoordinator()
    /// 使い方の説明（IntroView）を見終えたか。初回起動だけ出す。
    @AppStorage("hasSeenIntro") private var hasSeenIntro = false

    var body: some View {
        Group {
            if store.profile == nil {
                if hasSeenIntro {
                    OnboardingView()
                } else {
                    IntroView { hasSeenIntro = true }
                }
            } else {
                HomeView()
            }
        }
        .environmentObject(store)
        .environmentObject(friends)
        .environmentObject(invites)
        .onOpenURL { invites.handle($0) }
        .task { store.syncToFirestore() }   // 前回の保存に失敗していても、起動時にもう一度送る
        .onChange(of: store.profile == nil) { _, _ in processInvite() }
        .onChange(of: invites.pendingToken) { _, _ in processInvite() }
        .onChange(of: invites.isProcessing) { _, _ in processInvite() }
        .task { processInvite() }
        // 招待を受けたら「友達と交換しました」を約1.5秒出して、その友達のプロフィールを開く
        .overlay {
            if let session = invites.session {
                ExchangeBanner(friend: friends.friend(id: session.friendID), icon: friends.icon(for: session.friendID))
                    .transition(.opacity)
            }
        }
        .task(id: invites.session?.id) {
            guard let id = invites.session?.id else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            invites.openFriendID = id
            invites.session = nil
        }
        .animation(.default, value: invites.session?.id)
        .alert("招待を開けませんでした", isPresented: Binding(
            get: { invites.errorMessage != nil },
            set: { if !$0 { invites.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(invites.errorMessage ?? "")
        }
        .animation(.default, value: store.profile == nil)
        .animation(.default, value: hasSeenIntro)
    }

    /// 受け取った招待があれば、設定が終わっているときに処理する（設定がまだなら、終わるまで待つ）。
    private func processInvite() {
        invites.processPending(profileReady: store.profile != nil, store: store, friends: friends)
    }
}

/// 友達と交換した直後に出す表示（Figma「21 友達と交換（AirDrop・リンク）」）。
/// 背景のグローの上に、友達のカードと「交換しました」を出す。
private struct ExchangeBanner: View {
    let friend: Friend?
    var icon: Image? = nil

    var body: some View {
        ZStack {
            AppBackground(glow: .home)
            VStack(alignment: .leading, spacing: Spacing.s8) {
                HStack(alignment: .top, spacing: Spacing.s12) {
                    Avatar(initial: String((friend?.name ?? "友").prefix(1)), image: icon, size: 40)
                    NameAndID(name: friend?.name ?? "友達", userID: friend?.publicID ?? "")
                }
                Spacer(minLength: Spacing.s40)
                Text("\(friend?.name ?? "友達")と交換しました")
                    .textStyle(.headline)
                    .foregroundStyle(Color.textMain)
                Text("プロフィールを開きます…")
                    .textStyle(.callout)
                    .foregroundStyle(Color.textSub)
            }
            .padding(Spacing.s16)
            .frame(maxWidth: .infinity, minHeight: 200, alignment: .topLeading)
            .glassCard()
            .padding(.horizontal, Spacing.screen)
        }
        .ignoresSafeArea()
    }
}
