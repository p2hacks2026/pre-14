import SwiftUI

/// 友達のプロフィール（Figma Prototype v2「02 友達のページ」「27 友達を削除の確認」）。
/// アイコン・名前・@IDを中央に、「！ 見つけた」は数だけ、「¡ 見つけられた」はもらった言葉の丸。右上の「…」から友達を削除する。
struct FriendProfileView: View {
    let friendID: String
    /// 友達を消したあと、ホームまで戻る。
    let onDeleted: () -> Void
    @EnvironmentObject private var friends: FriendsStore
    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirm = false

    var body: some View {
        ZStack {
            AppBackground(glow: .profile)

            if let friend = friends.friend(id: friendID) {
                ScrollView {
                    VStack(spacing: Spacing.s24) {
                        header(friend)
                        counts(friend)
                        words(friend)
                    }
                    .padding(.horizontal, Spacing.screen)
                    .padding(.top, Spacing.s40 + Spacing.s24)
                    .padding(.bottom, Spacing.s24)
                }
                .overlay(alignment: .top) { topBar }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            friends.refreshProfile(friendID: friendID)
            friends.loadProfileWords(friendID: friendID)
        }
        .alert(
            "\(friends.friend(id: friendID)?.name ?? "友達") を友達から削除しますか？",
            isPresented: $showDeleteConfirm
        ) {
            Button("削除", role: .destructive) {
                friends.deleteFriend(id: friendID)
                onDeleted()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("\(friends.friend(id: friendID)?.name ?? "友達") との写真と言葉は見られなくなります。元には戻せません。")
        }
    }

    // MARK: 部品

    private var topBar: some View {
        HStack {
            IconButton(systemName: AppIcon.back.symbolName, label: "戻る") { dismiss() }
            Spacer()
            Menu {
                Button("友達を削除", role: .destructive) { showDeleteConfirm = true }
            } label: {
                Image(systemName: AppIcon.more.symbolName)
                    .imageScale(.large)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.textMain)
                    .frame(width: 44, height: 44)
                    .glassSurface(in: Circle())
            }
            .accessibilityLabel("その他")
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.s8)
    }

    private func header(_ friend: Friend) -> some View {
        VStack(spacing: Spacing.s4) {
            Avatar(initial: friend.initial, image: friends.icon(for: friend.id), size: 80)
                .padding(.bottom, Spacing.s8)
            Text(friend.name)
                .textStyle(.titleMedium)
                .foregroundStyle(Color.textMain)
            Text("@\(friend.publicID)")
                .textStyle(.callout)
                .foregroundStyle(Color.textSub)
        }
        .frame(maxWidth: .infinity)
    }

    /// 「！ 見つけた 8」「¡ 見つけられた 12」。数だけを見せる。この友達について数える。
    /// - ¡ 見つけられた：この友達がもらった言葉の数（下の丸と同じ。ほかの友達からのものも含む）。
    /// - ！ 見つけた：この友達が書いた言葉の累計（自分以外の相手に書いたものも含む）。まだ分からないときは、自分に書いてくれた数。
    /// サンプルの友達（UIDなし）は、決まった数を出す。
    private func counts(_ friend: Friend) -> some View {
        let found = friend.uid == nil ? friend.found : (friend.totalFound ?? friend.foundBy)
        let foundBy = friend.uid == nil ? friend.foundBy : receivedWords(friend).count
        return VStack(alignment: .leading, spacing: Spacing.s12) {
            MarkHeading(mark: .found, count: found)
            MarkHeading(mark: .foundBy, count: foundBy)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, Spacing.s4)
    }

    /// その友達がもらった言葉すべて（ほかの友達からのものも含む。写真は見えない）。
    /// 読み込めるまでは、自分が書いた言葉だけを出す。サンプルの友達は、決まった言葉を出す。
    private func receivedWords(_ friend: Friend) -> [String] {
        friends.profileWords[friend.id]
            ?? (friend.uid == nil ? friend.receivedWords : friend.photos.compactMap(\.word))
    }

    /// もらった言葉の丸。
    @ViewBuilder
    private func words(_ friend: Friend) -> some View {
        let received = receivedWords(friend)
        if received.isEmpty {
            Text("まだ言葉がありません。いいところが書かれると、ここに集まります")
                .textStyle(.callout)
                .foregroundStyle(Color.textSub)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            WordCluster(words: received)
        }
    }
}
