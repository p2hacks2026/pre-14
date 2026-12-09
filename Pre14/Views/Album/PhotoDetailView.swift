import SwiftUI

/// 写真の詳細（Figma「05〜07 写真の詳細」）。左右にめくって、「！ 相手のいいところ」「¡ 自分のいいところ」を見る。自分のいいところは1回だけ書ける。
struct PhotoDetailView: View {
    let friendID: String
    let startPhotoID: String
    @EnvironmentObject private var friends: FriendsStore
    @EnvironmentObject private var store: ProfileStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedID: String
    @State private var showComposer = false
    @State private var showDeleteConfirm = false

    init(friendID: String, photoID: String) {
        self.friendID = friendID
        self.startPhotoID = photoID
        _selectedID = State(initialValue: photoID)
    }

    private static let dateFormat: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter
    }()

    private var friend: Friend? { friends.friend(id: friendID) }
    private var photos: [AlbumPhoto] { friend?.photosOldestFirst ?? [] }
    private var index: Int { photos.firstIndex { $0.id == selectedID } ?? 0 }
    private var current: AlbumPhoto? { photos.first { $0.id == selectedID } }

    var body: some View {
        ZStack {
            ScreenBackground(glows: GlowPreset.home)

            if let friend, let photo = current {
                VStack(alignment: .leading, spacing: Spacing.s12) {
                    topBar
                    pager
                    meta(photo, friend: friend)
                    goodPoints(photo, friend: friend)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.top, Spacing.s8)
            }
        }
        .safeAreaInset(edge: .bottom) { writeButton }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showComposer) {
            GoodPointComposerView { text in
                friends.addMyWord(text, photoID: selectedID, friendID: friendID, myUID: store.uid)
            }
            .presentationDetents([.height(320)])
            .appSheetStyle()
        }
        .alert("この写真を削除しますか？", isPresented: $showDeleteConfirm) {
            Button("削除", role: .destructive) { deleteCurrent() }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("この写真と、そのコメントが削除されます。元には戻せません。")
        }
    }

    // MARK: 部品

    private var topBar: some View {
        HStack {
            BackButton()
            Spacer()
            Menu {
                Button("写真を削除", role: .destructive) { showDeleteConfirm = true }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.textMain)
                    .frame(width: 44, height: 44)
                    .glassBackground(Circle())
            }
        }
    }

    private var pager: some View {
        TabView(selection: $selectedID) {
            ForEach(photos) { photo in
                PhotoThumb(photo: photo, cornerRadius: Radius.card)
                    .overlay(alignment: .topLeading) {
                        if photo.isFirstMeeting { PhotoChip(text: "はじめまして").padding(Spacing.s12) }
                    }
                    .tag(photo.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .aspectRatio(1, contentMode: .fit)
        .overlay {
            HStack {
                arrow("chevron.left", enabled: index > 0) { move(-1) }
                Spacer()
                arrow("chevron.right", enabled: index < photos.count - 1) { move(1) }
            }
            .padding(.horizontal, Spacing.s8)
        }
        .overlay(alignment: .bottom) { dots.padding(.bottom, Spacing.s12) }
    }

    private func arrow(_ systemName: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        GlassCircleButton(systemName: systemName, size: 36, action: action)
            .opacity(enabled ? 1 : 0)
            .disabled(!enabled)
    }

    private var dots: some View {
        HStack(spacing: Spacing.s4) {
            ForEach(photos.indices.prefix(8), id: \.self) { dot in
                Circle()
                    .fill(dot == index ? Color.accent : Color.textMain.opacity(0.4))
                    .frame(width: 8, height: 8)
            }
        }
    }

    private func move(_ delta: Int) {
        let next = index + delta
        guard photos.indices.contains(next) else { return }
        withAnimation { selectedID = photos[next].id }
    }

    private func meta(_ photo: AlbumPhoto, friend: Friend) -> some View {
        let days = max(0, (Calendar.current.dateComponents([.day], from: friend.metAt, to: photo.takenAt).day ?? 0) + 1)
        return HStack(spacing: Spacing.s8) {
            Text(Self.dateFormat.string(from: photo.takenAt))
                .textStyle(.bodyEmphasis)
                .foregroundStyle(Color.textMain)
            Text("出会って\(days)日目")
                .textStyle(.caption)
                .foregroundStyle(Color.textSub)
        }
    }

    /// 自分が書いた言葉（！＝相手の、いいところを見つけた）。旧データの myComment も出す。
    private func mine(_ photo: AlbumPhoto) -> String? { photo.word ?? photo.myComment }
    private func theirs(_ photo: AlbumPhoto) -> String? { photo.friendWord ?? photo.friendComment }

    private func goodPoints(_ photo: AlbumPhoto, friend: Friend) -> some View {
        VStack(alignment: .leading, spacing: Spacing.gap) {
            if let text = mine(photo) {
                GoodPointCard(mark: .found, title: "\(friend.name) のいいところ", text: text)
            }
            if let text = theirs(photo) {
                GoodPointCard(mark: .foundBy, title: "あなたのいいところ", text: text)
            }
        }
    }

    @ViewBuilder
    private var writeButton: some View {
        if let photo = current, mine(photo) == nil {
            VStack(spacing: Spacing.s8) {
                AppButton(title: "いいところを書く", style: .glass) { showComposer = true }
                Text("いいところは1枚につき1つ、書けます")
                    .textStyle(.captionSmall)
                    .foregroundStyle(Color.textSub)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.s8)
        }
    }

    private func deleteCurrent() {
        let currentIndex = index
        let remaining = photos.filter { $0.id != selectedID }
        friends.deletePhoto(photoID: selectedID, friendID: friendID)
        if remaining.isEmpty {
            dismiss()   // 1枚も残らなければ、アルバムへ戻る
        } else {
            selectedID = remaining[min(currentIndex, remaining.count - 1)].id
        }
    }
}

/// いいところのカード（Figma: 写真の詳細の「！ 〜のいいところ」「¡ 〜のいいところ」）。
struct GoodPointCard: View {
    let mark: Mark
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s8) {
            Text("\(mark.symbol) \(title)")
                .textStyle(.label)
                .foregroundStyle(Color.textSub)
            WordChip(text: text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 23 いいところを書く（Figma「23 いいところを書く」）。下から出るシート。1枚につき1つ・12文字まで。
struct GoodPointComposerView: View {
    let onSend: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    private static let suggestions = ["やさしい", "おもしろい", "あたたかい", "かっこいい", "ていねい", "たのしい"]

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: Spacing.gap) {
            Text("いいところを書く")
                .textStyle(.headline)
                .foregroundStyle(Color.textMain)
                .padding(.top, Spacing.s20)
            InputField(label: "", placeholder: "相手のいいところ", text: $text, maxLength: 12)

            VStack(alignment: .leading, spacing: Spacing.s8) {
                Text("みんながよく使う")
                    .textStyle(.caption)
                    .foregroundStyle(Color.textSub)
                HStack(spacing: Spacing.s8) {
                    ForEach(Self.suggestions.prefix(3), id: \.self) { word in
                        Button { text = word } label: { WordChip(text: word) }
                            .buttonStyle(.plain)
                    }
                }
                HStack(spacing: Spacing.s8) {
                    ForEach(Self.suggestions.suffix(3), id: \.self) { word in
                        Button { text = word } label: { WordChip(text: word) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            AppButton(title: "完了") {
                onSend(trimmed)
                dismiss()
            }
            .disabled(trimmed.isEmpty)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.screen)
    }
}
