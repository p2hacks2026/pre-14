import SwiftUI

/// 04 写真の詳細（Figma「05 写真の詳細」）。左右にめくって、コメントを1回だけ書ける。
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
    private var photos: [AlbumPhoto] { friend?.photos ?? [] }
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
            CommentComposerView { text in
                friends.addMyComment(text, photoID: selectedID, friendID: friendID)
            }
            .presentationDetents([.height(320)])
            .appSheetStyle()
        }
        .alert("この写真を、この端末から消しますか？", isPresented: $showDeleteConfirm) {
            Button("削除", role: .destructive) { deleteCurrent() }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("この端末から、この写真を消します。相手の端末とサーバーには残ります。")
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

    private func comments(_ photo: AlbumPhoto, friend: Friend) -> some View {
        VStack(spacing: 10) {
            if let caption = photo.caption {
                PhotoCommentCard(
                    name: photo.foundByMe ? "あなたが見つけた、\(friend.name)のいいところ" : "\(friend.name)が見つけた、あなたのいいところ",
                    initial: photo.foundByMe ? "" : friend.initial,
                    colors: photo.foundByMe ? (0xFF9B8E, 0xE9E4DA) : (friend.colors.from, 0xE9E4DA),
                    text: caption
                )
            }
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
        if let photo = current, photo.myComment == nil {
            VStack(spacing: 6) {
                GlassPillButton(title: "コメントを書く") { showComposer = true }
                Text("コメントは1枚につき1回だけ書けます")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.appTextSub)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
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

/// 05 コメントを書く（Figma「23 コメントを書く」）。下から出るシート。
struct CommentComposerView: View {
    let onSend: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 10) {
            Text("ひと言コメント")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.appText)
                .padding(.top, 20)
            Text("コメントは1枚につき1回だけ書けます")
                .font(.system(size: 12))
                .foregroundStyle(Color.appTextSub)

            TextEditor(text: $text)
                .focused($focused)
                .scrollContentBackground(.hidden)
                .font(.system(size: 15))
                .foregroundStyle(Color.appText)
                .tint(Color.appAccent)
                .padding(10)
                .frame(height: 110)
                .glassBackground(RoundedRectangle(cornerRadius: 16))
                .onChange(of: text) { _, value in
                    if value.count > 100 { text = String(value.prefix(100)) }
                }

            PrimaryButton(title: "送る", isEnabled: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                onSend(text)
                dismiss()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .onAppear { focused = true }
    }
}

/// いいところを見つけたときの、ひと言を書くシート。写真を撮ったあとに出して、「送る」で友達へ送る。
struct GoodPointComposerView: View {
    let friendName: String
    let image: UIImage
    let onSend: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 12) {
            Text("\(friendName)のいいところ")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.appText)
                .padding(.top, 20)
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            TextField("いいところを一言で（例：やさしい）", text: $text, axis: .vertical)
                .focused($focused)
                .font(.system(size: 15))
                .foregroundStyle(Color.appText)
                .tint(Color.appAccent)
                .lineLimit(1...3)
                .padding(12)
                .glassBackground(RoundedRectangle(cornerRadius: 16))
                .onChange(of: text) { _, value in
                    if value.count > 12 { text = String(value.prefix(12)) }
                }
            PrimaryButton(title: "送る", isEnabled: !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                onSend(text.trimmingCharacters(in: .whitespacesAndNewlines))
                dismiss()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .onAppear { focused = true }
    }
}
