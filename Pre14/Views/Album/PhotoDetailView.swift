import SwiftUI

/// 04 写真の詳細（Figma「05 写真の詳細」）。左右にめくって、相手のいいところを1つだけ書ける（Figma 23）。
struct PhotoDetailView: View {
    let friendID: String
    let startPhotoID: String
    @EnvironmentObject private var friends: FriendsStore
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
                VStack(alignment: .leading, spacing: 14) {
                    topBar
                    pager
                    meta(photo, friend: friend)
                    goodPoint(photo, friend: friend)
                    comments(photo, friend: friend)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
        }
        .safeAreaInset(edge: .bottom) { commentButton }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showComposer) {
            GoodPointComposerView(friendName: friend?.name ?? "友達") { word in
                friends.setMyWord(word, photoID: selectedID, friendID: friendID)
            }
            .presentationDetents([.height(470)])
            .appSheet()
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
                    .foregroundStyle(Color.appText)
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
                        if photo.isFirstMeeting { PhotoChip(text: "はじめまして").padding(12) }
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
            .padding(.horizontal, 8)
        }
        .overlay(alignment: .bottom) { dots.padding(.bottom, 12) }
    }

    private func arrow(_ systemName: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        GlassCircleButton(systemName: systemName, size: 36, action: action)
            .opacity(enabled ? 1 : 0)
            .disabled(!enabled)
    }

    private var dots: some View {
        HStack(spacing: 6) {
            ForEach(photos.indices.prefix(8), id: \.self) { dot in
                Circle()
                    .fill(dot == index ? Color.appAccent : Color.appText.opacity(0.4))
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
        return HStack(spacing: 8) {
            Text(Self.dateFormat.string(from: photo.takenAt))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.appText)
            Text("出会って\(days)日目")
                .font(.system(size: 12))
                .foregroundStyle(Color.appTextSub)
        }
    }

    /// 自分が書いた、相手のいいところ（！）。
    @ViewBuilder
    private func goodPoint(_ photo: AlbumPhoto, friend: Friend) -> some View {
        if let word = photo.word {
            VStack(alignment: .leading, spacing: Spacing.s8) {
                Text("\(Mark.found.symbol) \(friend.name) のいいところ")
                    .textStyle(.caption)
                    .foregroundStyle(Color.textSub)
                WordChip(text: word)
            }
        }
    }

    private func comments(_ photo: AlbumPhoto, friend: Friend) -> some View {
        VStack(spacing: 10) {
            if let text = photo.friendComment {
                PhotoCommentCard(name: "\(friend.name) のひと言", initial: friend.initial, colors: (friend.colors.from, 0xE9E4DA), text: text)
            }
            if let text = photo.myComment {
                PhotoCommentCard(name: "あなたのひと言", initial: "", colors: (0xFF9B8E, 0xE9E4DA), text: text)
            }
        }
    }

    @ViewBuilder
    private var commentButton: some View {
        if let photo = current, photo.word == nil {
            VStack(spacing: Spacing.s8) {
                AppButton(title: "いいところを書く", style: .glass) { showComposer = true }
                Text("1枚につき、いいところを1つ書けます")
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

/// コメントの吹き出し（写真に付く、名前入りのコメント。DesignSystemのCommentBubbleとは別物）。
struct PhotoCommentCard: View {
    let name: String
    let initial: String
    let colors: (UInt32, UInt32)
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AvatarView(initial: initial, colors: colors, size: 28)
                Text(name)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.appTextSub)
            }
            Text(text)
                .font(.system(size: 17))
                .foregroundStyle(Color.appText)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassBackground(RoundedRectangle(cornerRadius: 16))
    }
}

/// 23 いいところを書く（Figma「23 コメントを書く」）。下から出るシート。
/// 1枚につき1つ・12文字まで。「みんながよく使う」候補を押すか、自分で入力する。
struct GoodPointComposerView: View {
    let friendName: String
    let onSend: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var word = ""

    static let wordLimit = 12
    /// 「みんながよく使う」候補（Figma 23）。
    static let candidates = ["やさしい", "おもしろい", "オシャレ", "聞き上手", "話しやすい", "がんばりや"]

    private var trimmed: String { word.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: Spacing.s8) {
            Text("\(friendName)のいいところ")
                .textStyle(.headline)
                .foregroundStyle(Color.textMain)
                .padding(.top, Spacing.s24)
            Text("1枚につき1つまで・\(Self.wordLimit)文字くらいまで")
                .textStyle(.caption)
                .foregroundStyle(Color.textSub)

            VStack(alignment: .leading, spacing: Spacing.s12) {
                Text("この写真のいいところ")
                    .textStyle(.caption)
                    .foregroundStyle(Color.textSub)
                if !trimmed.isEmpty {
                    selectedChip
                }
                InputField(
                    label: "",
                    placeholder: "いいところを入力（例：笑顔がすてき）",
                    text: $word,
                    maxLength: Self.wordLimit
                )
                Text("みんながよく使う")
                    .textStyle(.caption)
                    .foregroundStyle(Color.textSub)
                    .padding(.top, Spacing.s4)
                GoodPointFlowLayout(spacing: Spacing.s8) {
                    ForEach(Self.candidates, id: \.self) { candidate in
                        Button { word = candidate } label: {
                            candidateChip(candidate)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(Spacing.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard()
            .padding(.top, Spacing.s12)

            Spacer(minLength: 0)

            AppButton(title: "送る") {
                onSend(trimmed)
                dismiss()
            }
            .disabled(trimmed.isEmpty)
            .padding(.bottom, Spacing.s8)
        }
        .padding(.horizontal, Spacing.screen)
    }

    /// いま選んでいる言葉。× で消せる。
    private var selectedChip: some View {
        HStack(spacing: Spacing.s8) {
            Text(trimmed).textStyle(.callout)
            Button { word = "" } label: {
                Image(systemName: "xmark")
                    .imageScale(.small)
            }
            .accessibilityLabel("消す")
        }
        .foregroundStyle(Color.textMain)
        .padding(.horizontal, Spacing.s12)
        .padding(.vertical, Spacing.s8)
        .background(Color.glassStrong, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.accent, lineWidth: 1.5))
    }

    private func candidateChip(_ text: String) -> some View {
        Text(text)
            .textStyle(.callout)
            .foregroundStyle(Color.textMain)
            .padding(.horizontal, Spacing.s12)
            .padding(.vertical, Spacing.s8)
            .background(Color.glass, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.glassStroke, lineWidth: 1))
    }
}

/// 子を左から右へ並べ、入りきらなければ次の行へ送る。
private struct GoodPointFlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(in: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(in: bounds.width, subviews: subviews)
        for (index, origin) in result.origins.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(in width: CGFloat, subviews: Subviews) -> (origins: [CGPoint], size: CGSize) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (origins, CGSize(width: maxX, height: y + rowHeight))
    }
}
