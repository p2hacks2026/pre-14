import SwiftUI

/// 02 My（プロフィール）。Figma「03 My」からQRは除き、AirDropで友達を招待するボタンにしてある。
struct MyView: View {
    @EnvironmentObject private var store: ProfileStore
    @EnvironmentObject private var friends: FriendsStore
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var showPhotoList = false
    @State private var shareItem: ShareItem?
    @State private var isPreparingInvite = false
    @State private var inviteError: String?

    var body: some View {
        let profile = store.profile ?? MyProfile()

        ZStack(alignment: .top) {
            ScreenBackground(glows: GlowPreset.my)

            VStack(alignment: .leading, spacing: 14) {
                topBar
                header(profile)
                foundByRow
                InfoCard(rows: [
                    ("所在地", profile.location),
                    ("星座", profile.zodiacSign),
                    ("MBTI", profile.mbti),
                    ("一言", profile.bio),
                ])
                inviteSection
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .sheet(isPresented: $isEditing) {
            OnboardingView(mode: .edit, profile: profile) { isEditing = false }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items)
                .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $showPhotoList) {
            NavigationStack { MyPhotoListView() }
        }
    }

    /// 「¡ 見つけられた N」と「一覧 ›」。友達に書いてもらった写真の一覧（03b）へ。
    /// My v2（！¡の数と言葉の丸）ができたら、そちらの見出しに置き換える。
    private var foundByRow: some View {
        HStack {
            MarkHeading(mark: .foundBy, count: friends.friends.reduce(0) { $0 + $1.foundBy })
            Spacer()
            SmallOutlineButton(title: "一覧") { showPhotoList = true }
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            GlassCircleButton(systemName: "xmark") { dismiss() }
            Spacer()
            Button("編集") { isEditing = true }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.appText)
                .padding(.horizontal, 16)
                .frame(height: 34)
                .glassBackground(Capsule())
            IconButton(systemName: "square.and.arrow.up", label: "友達を招待") { startInvite() }
        }
    }

    private func header(_ profile: MyProfile) -> some View {
        HStack(spacing: 16) {
            AvatarView(initial: profile.initial, colors: (0xFF9B8E, 0xE9E4DA), size: 80, image: store.icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(profile.name)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text("@\(profile.publicID)")
                    .font(.system(size: 15))
                    .foregroundStyle(Color.appTextSub)
            }
        }
        .padding(.top, 8)
    }

    // MARK: AirDropで友達を招待

    private var inviteSection: some View {
        VStack(spacing: Spacing.s8) {
            AppButton(title: isPreparingInvite ? "招待を準備中…" : "友達を招待", style: .glass) { startInvite() }
                .disabled(isPreparingInvite)
            Text("近くの友達にはAirDropで、離れた友達にはメッセージなどで、招待リンクを送れます。友達がリンクを開くと、2人のアルバムができます")
                .textStyle(.caption)
                .foregroundStyle(Color.textSub)
                .multilineTextAlignment(.center)
            if let inviteError {
                Text(inviteError)
                    .textStyle(.caption)
                    .foregroundStyle(Color.danger)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, Spacing.s8)
    }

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
                            shareItem = ShareItem(items: [InviteShareSource(url: url)])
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
