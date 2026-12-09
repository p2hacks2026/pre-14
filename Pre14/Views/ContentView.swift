import SwiftUI

/// 最初に表示する画面。はじめての設定が終わっていなければ設定へ、終わっていればホームへ。
/// AirDropで届いた招待リンク（pre14://invite?token=...）も、ここで受け取る。
struct ContentView: View {
    @StateObject private var store = ProfileStore()
    @StateObject private var friends = FriendsStore()
    @StateObject private var invites = InviteCoordinator()

    var body: some View {
        Group {
            if store.profile == nil {
                OnboardingView()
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
        .fullScreenCover(item: $invites.session) { session in
            MeetingFlowView(friendID: session.friendID)
                .environmentObject(store)
                .environmentObject(friends)
                .environmentObject(invites)
        }
        .alert("招待を開けませんでした", isPresented: Binding(
            get: { invites.errorMessage != nil },
            set: { if !$0 { invites.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(invites.errorMessage ?? "")
        }
        .animation(.default, value: store.profile == nil)
    }

    /// 受け取った招待があれば、設定が終わっているときに処理する（設定がまだなら、終わるまで待つ）。
    private func processInvite() {
        invites.processPending(profileReady: store.profile != nil, store: store, friends: friends)
    }
}
