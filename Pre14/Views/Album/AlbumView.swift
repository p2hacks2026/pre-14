import SwiftUI

/// 画面遷移の行き先。
enum Route: Hashable {
    case album(String)                  // 友達ID（= アルバムID）
    case photo(String, String)          // 友達ID, 写真ID
    case friendProfile(String)          // 友達ID
}

/// 03 2人のアルバム（Figma「04 2人のアルバム」）。
struct AlbumView: View {
    let friendID: String
    @Binding var path: [Route]
    @EnvironmentObject private var friends: FriendsStore
    @EnvironmentObject private var store: ProfileStore
    @State private var showAddPhoto = false
    @State private var pendingImage: UIImage?
    /// true なら「見つけた」（自分が撮った）、false なら「見つけられた」（相手が撮ってくれた）。
    @State private var showFound = true

    private static let dateFormat: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return formatter
    }()

    var body: some View {
        ZStack {
            ScreenBackground(glows: GlowPreset.home)

            if let friend = friends.friend(id: friendID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header(friend)
                        segment(friend)
                        let shown = showFound ? friend.foundPhotos : friend.foundByFriendPhotos
                        if shown.isEmpty {
                            emptyState
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                ForEach(shown) { photo in
                                    goodPoint(photo, friendID: friend.id)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 64)
                    .padding(.bottom, 24)
                }
                .overlay(alignment: .top) { topBar }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        // 開くたびに、相手が足した写真も読み込む（ホームに戻らなくても、並ぶようにする）
        .task { friends.loadPhotos(albumID: friendID) }
        .photoSourceFlow(isPresented: $showAddPhoto, title: "いいところを見つけた！", cameraCaption: "友達のいいところを撮ろう") { image in
            pendingImage = image
        }
        .sheet(isPresented: Binding(get: { pendingImage != nil }, set: { if !$0 { pendingImage = nil } })) {
            if let image = pendingImage {
                GoodPointComposerView(friendName: friends.friend(id: friendID)?.name ?? "友達", image: image) { caption in
                    friends.addPhoto(image, caption: caption, to: friendID, myUID: store.uid)
                    showFound = true
                }
                .presentationDetents([.height(420)])
                .appSheetStyle()
            }
        }
    }

    private var topBar: some View {
        HStack {
            BackButton()
            Spacer()
            GlassCircleButton(systemName: "plus", tint: .appAccent) { showAddPhoto = true }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private func header(_ friend: Friend) -> some View {
        HStack(spacing: 14) {
            AvatarView(initial: friend.initial, colors: (friend.colors.from, 0xE9E4DA), size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(friend.name)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text(friend.subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.appTextSub)
                Button { path.append(.friendProfile(friend.id)) } label: {
                    Text("プロフィールを表示")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.appAccent)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func segment(_ friend: Friend) -> some View {
        HStack(spacing: 2) {
            ForEach([true, false], id: \.self) { found in
                let count = found ? friend.foundPhotos.count : friend.foundByFriendPhotos.count
                Button { showFound = found } label: {
                    Text("\(found ? "見つけた" : "見つけられた") \(count)！")
                        .font(.system(size: 13, weight: showFound == found ? .bold : .medium))
                        .foregroundStyle(showFound == found ? Color.appBase : Color.appText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(showFound == found ? Color.appText : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .glassBackground(Capsule())
    }

    /// 写真1枚とひと言のカード。
    private func goodPoint(_ photo: AlbumPhoto, friendID: String) -> some View {
        Button { path.append(.photo(friendID, photo.id)) } label: {
            VStack(alignment: .leading, spacing: 6) {
                PhotoThumb(photo: photo, cornerRadius: 16)
                    .aspectRatio(1, contentMode: .fit)
                Text(photo.caption ?? " ")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.appText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        Text(showFound ? "まだ見つけていません。＋でいいところを撮ろう" : "まだ見つけられていません")
            .font(.system(size: 15))
            .foregroundStyle(Color.appTextSub)
            .frame(maxWidth: .infinity, minHeight: 200)
            .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
    }

    // MARK: 上のグリッド（はじめましての1枚 + 4枚）

    private func topGrid(_ friend: Friend) -> some View {
        GeometryReader { geometry in
            let side = (geometry.size.width - 8) / 2
            let tile = (side - 8) / 2
            HStack(alignment: .top, spacing: 8) {
                if let hero = friend.heroPhoto {
                    Button { path.append(.photo(friend.id, hero.id)) } label: {
                        PhotoThumb(photo: hero, cornerRadius: Radius.card)
                            .overlay(alignment: .topLeading) {
                                if hero.isFirstMeeting { PhotoChip(text: "はじめまして").padding(10) }
                            }
                            .overlay(alignment: .bottomLeading) {
                                Text(Self.dateFormat.string(from: hero.takenAt))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color.appText)
                                    .padding(12)
                            }
                    }
                    .buttonStyle(.plain)
                    .frame(width: side, height: side)
                }
                VStack(spacing: 8) {
                    ForEach(0..<2, id: \.self) { row in
                        HStack(spacing: 8) {
                            ForEach(0..<2, id: \.self) { column in
                                let index = row * 2 + column
                                if index < friend.topTiles.count {
                                    let photo = friend.topTiles[index]
                                    Button { path.append(.photo(friend.id, photo.id)) } label: {
                                        PhotoThumb(photo: photo)
                                    }
                                    .buttonStyle(.plain)
                                    .frame(width: tile, height: tile)
                                } else {
                                    Color.clear.frame(width: tile, height: tile)
                                }
                            }
                        }
                    }
                }
                .frame(width: side)
            }
        }
        .aspectRatio(362.0 / 177.0, contentMode: .fit)
    }

    // MARK: 節目ごとの横スクロール

    private func milestone(_ label: String, date: Date, photos: [AlbumPhoto]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle().fill(Color.appAccent).frame(width: 8, height: 8)
                Text(label)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text(Self.dateFormat.string(from: date))
                    .font(.system(size: 12))
                    .foregroundStyle(Color.appTextSub)
                Rectangle().fill(Color.appGlassStroke).frame(height: 1)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(photos) { photo in
                        Button { path.append(.photo(friendID, photo.id)) } label: {
                            PhotoThumb(photo: photo)
                        }
                        .buttonStyle(.plain)
                        .frame(width: 130, height: 130)
                    }
                }
            }
            // 画面の右端まで流す（左右の余白20を、スクロールの外にはみ出させる）
            .padding(.trailing, -20)
        }
    }
}
