import SwiftUI

/// 03 My（Figma Prototype v2「03 My」）。
/// アイコン・名前・@IDを中央に、「！ 見つけた」「¡ 見つけられた」の数と、もらった言葉の丸。丸を押すとその写真の詳細へ。
/// 右上の共有ボタンから、AirDropなどで友達を招待する。
struct MyView: View {
    /// 丸を押したときの処理（友達ID、写真ID）。
    var onOpenPhoto: (String, String) -> Void = { _, _ in }

    @EnvironmentObject private var store: ProfileStore
    @EnvironmentObject private var friends: FriendsStore
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var showPhotoList = false
    @State private var inviteLink: InviteLink?
    @State private var isPreparingInvite = false
    @State private var inviteError: String?

    /// もらった言葉（¡）と、その写真。友達ごとの写真を、新しい順に並べる。
    private var receivedWords: [(word: String, friendID: String, photoID: String)] {
        friends.friends
            .flatMap { friend in
                friend.photos.compactMap { photo in
                    photo.friendWord.map { (word: $0, friendID: friend.id, photoID: photo.id, takenAt: photo.takenAt) }
                }
            }
            .sorted { $0.takenAt > $1.takenAt }
            .map { ($0.word, $0.friendID, $0.photoID) }
    }

    var body: some View {
        let profile = store.profile ?? MyProfile()
        let words = receivedWords

        ZStack {
            AppBackground(glow: .profile)

            ScrollView {
                VStack(spacing: Spacing.s24) {
                    header(profile)
                    counts(found: friends.friends.reduce(0) { $0 + $1.found },
                           foundBy: friends.friends.reduce(0) { $0 + $1.foundBy })
                    wordBubbles(words)
                    if let inviteError {
                        Text(inviteError)
                            .textStyle(.caption)
                            .foregroundStyle(Color.danger)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.top, Spacing.s40 + Spacing.s24)
                .padding(.bottom, Spacing.s24)
            }
            .overlay(alignment: .top) { topBar }
        }
        .sheet(isPresented: $isEditing) {
            OnboardingView(mode: .edit, profile: profile, onSaved: { isEditing = false }, onClose: { isEditing = false })
        }
        .fullScreenCover(isPresented: $showPhotoList) {
            NavigationStack { MyPhotoListView() }
        }
        .sheet(item: $inviteLink) { link in
            ShareProfileSheet(url: link.url)
                .presentationDetents([.height(360)])
                .appSheet()
        }
    }

    private var topBar: some View {
        HStack(spacing: Spacing.s8) {
            IconButton(systemName: AppIcon.close.symbolName, label: "閉じる") { dismiss() }
            Spacer()
            Button("編集") { isEditing = true }
                .textStyle(.bodyEmphasis)
                .foregroundStyle(Color.textMain)
                .padding(.horizontal, Spacing.s16)
                .frame(height: 44)
                .glassSurface(in: Capsule())
            IconButton(systemName: AppIcon.share.symbolName, label: "友達を招待") { startInvite() }
                .disabled(isPreparingInvite)
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.s8)
    }

    private func header(_ profile: MyProfile) -> some View {
        VStack(spacing: Spacing.s4) {
            Avatar(initial: profile.initial, image: store.icon.map { Image(uiImage: $0) }, size: 80, isMine: true)
                .padding(.bottom, Spacing.s8)
            Text(profile.name)
                .textStyle(.titleMedium)
                .foregroundStyle(Color.textMain)
            Text("@\(profile.publicID)")
                .textStyle(.callout)
                .foregroundStyle(Color.textSub)
        }
        .frame(maxWidth: .infinity)
    }

    /// 「！ 見つけた 24」「¡ 見つけられた 18」。数は友達ごとの数の合計（ホームの自分のカードと同じ）。
    private func counts(found: Int, foundBy: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s12) {
            MarkHeading(mark: .found, count: found)
            HStack {
                MarkHeading(mark: .foundBy, count: foundBy)
                Spacer()
                SmallOutlineButton(title: "一覧") { showPhotoList = true }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, Spacing.s4)
    }

    /// もらった言葉の丸。押すとその写真の詳細へ。
    @ViewBuilder
    private func wordBubbles(_ words: [(word: String, friendID: String, photoID: String)]) -> some View {
        if words.isEmpty {
            Text("まだ言葉がありません。友達にいいところを書いてもらうと、ここに集まります")
                .textStyle(.callout)
                .foregroundStyle(Color.textSub)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            WordCluster(words: words.map(\.word), onTap: { index in
                guard words.indices.contains(index) else { return }
                onOpenPhoto(words[index].friendID, words[index].photoID)
            })
        }
    }

    // MARK: AirDropで友達を招待

    /// 招待を作って、共有シート（AirDropを選べる）を出す。
    private func startInvite() {
        guard !isPreparingInvite else { return }
        isPreparingInvite = true
        inviteError = nil
        store.withUID { result in
            guard case .success = result else {
                Task { @MainActor in finishInvite(error: "ログインできませんでした。通信を確認してね") }
                return
            }
            InviteRepository.create { created in
                Task { @MainActor in
                    switch created {
                    case .success(let token):
                        if let url = InviteRepository.url(for: token) {
                            inviteLink = InviteLink(url: url)
                            finishInvite(error: nil)
                        } else {
                            finishInvite(error: "招待リンクを作れませんでした")
                        }
                    case .failure(let error):
                        finishInvite(error: "招待を作れませんでした: \(error.localizedDescription)")
                    }
                }
            }
        }
    }

    private func finishInvite(error: String?) {
        isPreparingInvite = false
        inviteError = error
    }
}

struct InviteLink: Identifiable {
    let url: URL
    var id: URL { url }
}

/// 22 共有（Figma「22 AirDrop（共有シート）」）。「AirDropで送る」と「リンクをコピー」だけ。
/// AirDropは相手の一覧をアプリから作れないので、押すとAirDropだけに絞った標準シートを出す。
struct ShareProfileSheet: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var showAirDrop = false
    @State private var copied = false

    var body: some View {
        VStack(spacing: Spacing.gap) {
            Text("共有")
                .textStyle(.headline)
                .foregroundStyle(Color.textMain)
            Text("AirDropで、近くの友達にプロフィールを送れます")
                .textStyle(.caption)
                .foregroundStyle(Color.textSub)
                .multilineTextAlignment(.center)
                .padding(.bottom, Spacing.s8)

            AppButton(title: "AirDropで送る", style: .primary) { showAirDrop = true }
            AppButton(title: copied ? "コピーしました" : "リンクをコピー", style: .glass) {
                UIPasteboard.general.string = InviteShareSource.message(for: url)
                copied = true
            }
            AppButton(title: "閉じる", style: .glass) { dismiss() }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.s24)
        .frame(maxHeight: .infinity, alignment: .top)
        .sheet(isPresented: $showAirDrop) {
            ShareSheet(items: [InviteShareSource(url: url)], excludedActivityTypes: UIActivity.ActivityType.allExceptAirDrop)
                .presentationDetents([.medium, .large])
        }
    }
}

/// 03b 自分の写真一覧（Figma「03b 自分の写真一覧（！と¡）」）。
/// 「¡ 見つけられた」＝友達が、自分のいいところを書いてくれた写真だけを、新しい順に3列で並べる。
/// 写真の左下に友達が書いた言葉、下に日付。写真を押すと写真の詳細へ。
struct MyPhotoListView: View {
    @EnvironmentObject private var friends: FriendsStore
    @Environment(\.dismiss) private var dismiss

    private struct Item: Identifiable {
        let friendID: String
        let photo: AlbumPhoto
        let word: String
        var id: String { photo.id }
    }

    private static let dateFormat: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return formatter
    }()

    /// 3列。列の間は 8pt（Figma: 115 の写真を 8 あけて並べる）。
    private let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.s8, alignment: .top), count: 3)

    private var items: [Item] {
        friends.friends
            .flatMap { friend in
                friend.photos.compactMap { photo in
                    photo.friendWord.map { Item(friendID: friend.id, photo: photo, word: $0) }
                }
            }
            .sorted { $0.photo.takenAt > $1.photo.takenAt }
    }

    var body: some View {
        let items = items
        ZStack {
            AppBackground(glow: .home)

            VStack(alignment: .leading, spacing: Spacing.s16) {
                IconButton(systemName: AppIcon.back.symbolName, label: "戻る") { dismiss() }
                Text("\(Mark.foundBy.symbol) \(Mark.foundBy.title)")
                    .textStyle(.titleMedium)
                    .foregroundStyle(Color.textSub)
                    .padding(.top, Spacing.s8)
                Text("\(items.count)枚")
                    .textStyle(.caption)
                    .foregroundStyle(Color.textSub)

                if items.isEmpty {
                    Text("まだ写真がありません。友達が、あなたのいいところを書いてくれた写真が、ここに並びます")
                        .textStyle(.callout)
                        .foregroundStyle(Color.textSub)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Spacing.s16)
                        .frame(maxWidth: .infinity, minHeight: 160)
                        .glassCard()
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, alignment: .leading, spacing: Spacing.s12) {
                            ForEach(items) { item in
                                NavigationLink(value: Route.photo(item.friendID, item.photo.id)) {
                                    cell(item)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.bottom, Spacing.s24)
                    }
                    .scrollIndicators(.hidden)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.top, Spacing.s8)
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Route.self) { route in
            if case .photo(let friendID, let photoID) = route {
                PhotoDetailView(friendID: friendID, photoID: photoID)
            }
        }
    }

    private func cell(_ item: Item) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s4) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay(PhotoFill(photo: item.photo))
                .clipShape(RoundedRectangle(cornerRadius: Radius.photo, style: .continuous))
                .overlay(alignment: .bottomLeading) {
                    WordChip(text: item.word, mark: .foundBy, size: .small)
                        .padding(Spacing.s4)
                }
            Text(Self.dateFormat.string(from: item.photo.takenAt))
                .textStyle(.caption)
                .foregroundStyle(Color.textSub)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    MyView()
        .environmentObject(ProfileStore.preview)
        .environmentObject(FriendsStore.preview)
}
