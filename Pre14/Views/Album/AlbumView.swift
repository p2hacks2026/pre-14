import SwiftUI

/// 画面遷移の行き先。
enum Route: Hashable {
    case album(String)                  // 友達ID（= アルバムID）
    case photo(String, String)          // 友達ID, 写真ID
    case friendProfile(String)          // 友達ID
}

/// 02 友達との写真（Figma Prototype v2「02 友達との写真」）。
/// 上にアイコン・名前・@ID・「出会って〇日・写真〇枚」と「プロフィール ›」。
/// その下に、写真だけを古い順に3列で並べ、写真の下に日付を出す。右上の＋で写真を足す。
struct AlbumView: View {
    let friendID: String
    @Binding var path: [Route]
    @EnvironmentObject private var friends: FriendsStore
    @EnvironmentObject private var store: ProfileStore
    @State private var showAddPhoto = false

    private static let dateFormat: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return formatter
    }()

    /// 3列。列の間は 8pt（Figma: 115 の写真を 8 あけて並べる）。
    private let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.s8, alignment: .top), count: 3)

    var body: some View {
        ZStack {
            AppBackground(glow: .home)

            if let friend = friends.friend(id: friendID) {
                VStack(spacing: Spacing.s16) {
                    topBar
                    ScrollView {
                        VStack(alignment: .leading, spacing: Spacing.s20) {
                            header(friend)
                            if friend.photos.isEmpty {
                                emptyState
                            } else {
                                photoGrid(friend)
                            }
                        }
                        .padding(.bottom, Spacing.s24)
                    }
                    .scrollIndicators(.hidden)
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.top, Spacing.s8)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            store.withUID { result in
                if case .success(let uid) = result {
                    Task { @MainActor in friends.startListeningPhotos(friendID: friendID, myUID: uid) }
                }
            }
        }
        .onDisappear { friends.stopListeningPhotos(friendID: friendID) }
        .alert("送れませんでした", isPresented: Binding(
            get: { friends.sendError != nil },
            set: { if !$0 { friends.sendError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(friends.sendError ?? "")
        }
        .fullScreenCover(isPresented: $showAddPhoto) {
            if let friend = friends.friend(id: friendID) {
                PhotoWordFlow(friendID: friend.id, caption: "\(friend.name) と撮ります") { id, image, word in
                    friends.addPhoto(image, to: id, myUID: store.uid, word: word)
                }
            }
        }
    }

    // MARK: 部品

    private var topBar: some View {
        HStack {
            DismissButton()
            Spacer()
            IconButton(systemName: AppIcon.add.symbolName, label: "写真を追加") { showAddPhoto = true }
        }
    }

    private func header(_ friend: Friend) -> some View {
        HStack(spacing: Spacing.gap) {
            Avatar(initial: friend.initial, image: friends.icon(for: friend.id), size: 56)
            VStack(alignment: .leading, spacing: Spacing.s4) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s8) {
                    Text(friend.name)
                        .textStyle(.titleSmall)
                        .foregroundStyle(Color.textMain)
                    if !friend.publicID.isEmpty {
                        Text("@\(friend.publicID)")
                            .textStyle(.caption)
                            .foregroundStyle(Color.textSub)
                    }
                }
                .lineLimit(1)
                Text(friend.subtitle)
                    .textStyle(.caption)
                    .foregroundStyle(Color.textSub)
            }
            Spacer(minLength: Spacing.s8)
            SmallOutlineButton(title: "プロフィール") { path.append(.friendProfile(friend.id)) }
        }
    }

    private var emptyState: some View {
        Text("まだ写真がありません。右上の＋から撮ってみよう")
            .textStyle(.callout)
            .foregroundStyle(Color.textSub)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.s16)
            .frame(maxWidth: .infinity, minHeight: 200)
            .glassCard()
    }

    // MARK: 写真（古い順・3列）

    private func photoGrid(_ friend: Friend) -> some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Spacing.s12) {
            ForEach(friend.photosOldestFirst) { photo in
                Button { path.append(.photo(friend.id, photo.id)) } label: {
                    VStack(alignment: .leading, spacing: Spacing.s4) {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(PhotoFill(photo: photo))
                            .clipShape(RoundedRectangle(cornerRadius: Radius.photo, style: .continuous))
                        Text(Self.dateFormat.string(from: photo.takenAt))
                            .textStyle(.caption)
                            .foregroundStyle(Color.textSub)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Self.dateFormat.string(from: photo.takenAt) + "の写真")
            }
        }
    }
}

#Preview {
    NavigationStack {
        AlbumView(friendID: "sample-sayo", path: .constant([]))
    }
    .environmentObject(ProfileStore.preview)
    .environmentObject(FriendsStore.preview)
}
