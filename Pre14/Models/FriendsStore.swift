import Foundation
import SwiftUI

/// 友達（アルバム）の一覧と、画面からの操作。
/// - 本物: Firestoreの `albums`（招待で作ったもの）。写真は、`AppConfig.photoUploadEnabled` が true のときStorageにも保存する（false なら端末内だけ）。
/// - 仮: サンプルの友達、リマインダー設定、コメント（端末内だけ）。
@MainActor
final class FriendsStore: ObservableObject {
    @Published private(set) var friends: [Friend] = []

    private let hiddenKey = "hiddenAlbumIDs"
    private let hiddenPhotosKey = "hiddenPhotoIDs"
    private let defaults: UserDefaults
    /// 自分のUID（読み込み時に覚える。写真が「自分が見つけた」か「相手が見つけた」かの判定に使う）。
    private var myUID: String?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        friends = AppConfig.showSampleFriends ? Friend.samples : []
    }

    func friend(id: String) -> Friend? { friends.first { $0.id == id } }

    // MARK: Firestoreから読む

    /// 自分が入っているアルバムを読み込み、相手のプロフィールを取って友達にする。
    func reload(myUID: String) {
        self.myUID = myUID
        FirestoreRepository.fetchAlbums(for: myUID) { [weak self] result in
            switch result {
            case .failure(let error):
                // 複合インデックスが無いときは、コンソールに作成用のリンク付きで出る
                print("アルバムの読み込みに失敗: \(error)")
            case .success(let albums):
                Task { @MainActor in self?.load(albums, myUID: myUID) }
            }
        }
    }

    private func load(_ albums: [Album], myUID: String) {
        let hidden = hiddenAlbumIDs
        for album in albums where !hidden.contains(album.id) {
            guard let otherUID = album.memberUIDs.first(where: { $0 != myUID }) else { continue }
            FirestoreRepository.fetchUserProfile(uid: otherUID) { [weak self] result in
                guard case .success(let profile) = result else { return }
                Task { @MainActor in
                    self?.upsert(Friend(
                        id: album.id, uid: otherUID,
                        name: profile?.name ?? "友達", publicID: profile?.publicID ?? "",
                        location: profile?.location ?? "", zodiacSign: profile?.zodiacSign ?? "",
                        mbti: profile?.mbti ?? "", bio: profile?.bio ?? "",
                        colors: Self.colors(for: album.id), metAt: album.metAt,
                        lastUpdatedAt: album.lastUpdatedAt ?? album.metAt
                    ))
                    self?.loadPhotos(albumID: album.id)
                }
            }
        }
    }

    /// アルバムの写真をFirestoreとStorageから読み、端末にまだ無いものを足す（相手が撮った写真や、再起動後の自分の写真）。
    /// `AppConfig.photoUploadEnabled` が false の間は、Storageを使わないので何もしない。
    func loadPhotos(albumID: String) {
        guard AppConfig.photoUploadEnabled else { return }
        FirestoreRepository.fetchPhotos(in: albumID) { [weak self] result in
            switch result {
            case .failure(let error):
                print("写真の一覧の読み込みに失敗: \(error)")
            case .success(let photos):
                Task { @MainActor in
                    guard let self else { return }
                    let known = Set(self.friend(id: albumID)?.photos.map(\.id) ?? [])
                    let hidden = self.hiddenPhotoIDs
                    for photo in photos where !known.contains(photo.id) && !hidden.contains(photo.id) {
                        self.download(photo, albumID: albumID)
                    }
                }
            }
        }
    }

    private func download(_ photo: Photo, albumID: String) {
        PhotoStorageRepository.download(imagePath: photo.imagePath) { [weak self] result in
            switch result {
            case .failure(let error):
                print("写真の読み込みに失敗: \(error)")
            case .success(let data):
                guard let image = UIImage(data: data) else { return }
                Task { @MainActor in self?.insertRemote(photo, image: image, albumID: albumID) }
            }
        }
    }

    /// 読み込んだ写真を、アルバムの並び（「はじめましての1枚」が先頭、あとは撮った順）に入れる。
    private func insertRemote(_ photo: Photo, image: UIImage, albumID: String) {
        guard let f = friends.firstIndex(where: { $0.id == albumID }),
              !friends[f].photos.contains(where: { $0.id == photo.id }) else { return }
        let friend = friends[f]
        let item = AlbumPhoto(
            id: photo.id, colors: friend.colors, image: image, takenAt: photo.capturedAt,
            isFirstMeeting: photo.isFirstMeeting,
            milestone: photo.isFirstMeeting ? nil : friend.milestoneLabel(at: photo.capturedAt),
            caption: photo.caption,
            foundByMe: photo.postedByUID == myUID
        )
        var photos = friends[f].photos + [item]
        photos.sort { lhs, rhs in
            if lhs.isFirstMeeting != rhs.isFirstMeeting { return lhs.isFirstMeeting }
            return lhs.takenAt < rhs.takenAt
        }
        friends[f].photos = photos
        friends[f].lastUpdatedAt = max(friends[f].lastUpdatedAt, photo.postedAt)
    }

    /// 投稿して、Firestore側のIDが決まったら、端末内の写真のIDをそれに合わせる（あとで読み込んだときに二重にならないように）。
    private func replacePhotoID(_ oldID: String, with newID: String, friendID: String) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }),
              let p = friends[f].photos.firstIndex(where: { $0.id == oldID }) else { return }
        // 先に読み込まれて、同じIDがすでにあれば、端末内のほうを消す（二重にしない）
        if friends[f].photos.contains(where: { $0.id == newID }) {
            friends[f].photos.remove(at: p)
            return
        }
        let old = friends[f].photos[p]
        friends[f].photos[p] = AlbumPhoto(
            id: newID, colors: old.colors, image: old.image, takenAt: old.takenAt,
            isFirstMeeting: old.isFirstMeeting, milestone: old.milestone,
            friendComment: old.friendComment, myComment: old.myComment,
            caption: old.caption, foundByMe: old.foundByMe
        )
    }

    /// 同じアルバムが既にあれば、端末内の写真や設定を残したまま、プロフィールだけ更新する。
    func upsert(_ friend: Friend) {
        if let index = friends.firstIndex(where: { $0.id == friend.id }) {
            var updated = friend
            updated.photos = friends[index].photos
            updated.reminderOn = friends[index].reminderOn
            updated.reminderDays = friends[index].reminderDays
            friends[index] = updated
        } else {
            // 本物の友達を、サンプルより上に出す
            let firstSample = friends.firstIndex { $0.uid == nil } ?? friends.endIndex
            friends.insert(friend, at: firstSample)
        }
    }

    /// アルバムIDから、見た目用の色を決める（同じ友達はいつも同じ色）。
    static func colors(for id: String) -> GradientPair {
        let palette: [GradientPair] = [
            GradientPair(from: 0x2E5A7A, to: 0xFF9B8E), GradientPair(from: 0x7C5A8F, to: 0xFF6B5E),
            GradientPair(from: 0x1F3B57, to: 0x5FA8D3), GradientPair(from: 0x4A7F8C, to: 0xF4EFE6),
        ]
        let sum = id.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        return palette[sum % palette.count]
    }

    // MARK: 招待を受けたあと

    /// 招待を受けて、アルバムを作り（または取得して）友達に加える。成功すると、友達のIDを返す。
    func acceptInvite(token: String, myUID: String, completion: @escaping (Result<String, Error>) -> Void) {
        InviteRepository.accept(token: token) { result in
            switch result {
            case .failure(let error):
                completion(.failure(error))
            case .success(let inviterUID):
                FirestoreRepository.createOrGetAlbum(for: myUID, and: inviterUID, metAt: Date()) { albumResult in
                    switch albumResult {
                    case .failure(let error):
                        completion(.failure(error))
                    case .success(let albumID):
                        FirestoreRepository.fetchUserProfile(uid: inviterUID) { profileResult in
                            Task { @MainActor in
                                let profile = try? profileResult.get()
                                self.upsert(Friend(
                                    id: albumID, uid: inviterUID,
                                    name: profile?.name ?? "友達", publicID: profile?.publicID ?? "",
                                    location: profile?.location ?? "", zodiacSign: profile?.zodiacSign ?? "",
                                    mbti: profile?.mbti ?? "", bio: profile?.bio ?? "",
                                    colors: Self.colors(for: albumID), metAt: Date(), lastUpdatedAt: Date()
                                ))
                                self.unhide(albumID)
                                completion(.success(albumID))
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: 写真・コメント

    /// 「はじめましての1枚」を送る。ひと言は、自分のコメントとして付ける。
    func sendFirstPhoto(_ image: UIImage, greeting: String, to friendID: String, myUID: String?) {
        guard let index = friends.firstIndex(where: { $0.id == friendID }) else { return }
        let now = Date()
        let photo = AlbumPhoto(
            id: UUID().uuidString.lowercased(),
            colors: friends[index].colors, image: image, takenAt: now,
            isFirstMeeting: friends[index].photos.isEmpty, myComment: greeting,
            caption: greeting, foundByMe: true
        )
        friends[index].photos.insert(photo, at: 0)
        friends[index].lastUpdatedAt = now
        if photo.isFirstMeeting { friends[index].metAt = now }   // 出会った日は、はじめましての1枚を撮った日

        guard AppConfig.photoUploadEnabled, let myUID, let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
        let input = PhotoUploadInput(jpegData: jpeg, capturedAt: now, subjectUID: friends[index].uid, caption: greeting)
        FirestoreRepository.postPhotos([input], to: friendID, postedByUID: myUID) { result in
            switch result {
            case .failure(let error):
                print("写真の投稿に失敗: \(error)")
            case .success(let receipts):
                guard let receipt = receipts.first else { return }
                Task { @MainActor in self.replacePhotoID(photo.id, with: receipt.photoID, friendID: friendID) }
                FirestoreRepository.addComment(greeting, to: receipt.photoID, in: friendID, postedByUID: myUID) { commentResult in
                    if case .failure(let error) = commentResult { print("コメントの投稿に失敗: \(error)") }
                }
            }
        }
    }

    /// 友達のいいところを1つ送る（写真 + ひと言）。撮った順に後ろへ足す（先頭は「はじめましての1枚」のまま）。
    func addPhoto(_ image: UIImage, caption: String = "", to friendID: String, myUID: String?) {
        guard let index = friends.firstIndex(where: { $0.id == friendID }) else { return }
        let now = Date()
        let friend = friends[index]
        let photo = AlbumPhoto(
            id: UUID().uuidString.lowercased(),
            colors: friend.colors, image: image, takenAt: now,
            isFirstMeeting: friend.photos.isEmpty,
            milestone: friend.milestoneLabel(at: now),
            caption: caption.isEmpty ? nil : caption, foundByMe: true
        )
        friends[index].photos.append(photo)
        friends[index].lastUpdatedAt = now

        guard AppConfig.photoUploadEnabled, let myUID, let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
        let input = PhotoUploadInput(jpegData: jpeg, capturedAt: now, subjectUID: friend.uid, caption: caption)
        FirestoreRepository.postPhotos([input], to: friendID, postedByUID: myUID) { result in
            switch result {
            case .failure(let error):
                print("写真の投稿に失敗: \(error)")
            case .success(let receipts):
                guard let receipt = receipts.first else { return }
                Task { @MainActor in self.replacePhotoID(photo.id, with: receipt.photoID, friendID: friendID) }
            }
        }
    }

    /// 1枚につき1回だけ書ける。すでに書いていたら何もしない。
    func addMyComment(_ text: String, photoID: String, friendID: String) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }),
              let p = friends[f].photos.firstIndex(where: { $0.id == photoID }),
              friends[f].photos[p].myComment == nil else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        friends[f].photos[p].myComment = trimmed
        // TODO: Firestoreへ保存（写真の投稿が本物になったら CommentRepository を呼ぶ）
    }

    func deletePhoto(photoID: String, friendID: String) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }) else { return }
        friends[f].photos.removeAll { $0.id == photoID }
        defaults.set(Array(hiddenPhotoIDs.union([photoID])), forKey: hiddenPhotosKey)   // 読み込み直しても戻らないように
        // TODO: Firestore／Storageからも削除（削除用のRepositoryは未実装）
    }

    // MARK: 友達の設定

    func setReminder(on: Bool, friendID: String) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }) else { return }
        friends[f].reminderOn = on
    }

    func setReminderDays(_ days: Int, friendID: String) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }) else { return }
        friends[f].reminderDays = days
    }

    /// 友達を消す。Firestoreのアルバムを消す機能はまだ無いので、本物の友達は「この端末で非表示」にする。
    func deleteFriend(id: String) {
        friends.removeAll { $0.id == id }
        if !id.hasPrefix("sample-") {
            defaults.set(Array(hiddenAlbumIDs.union([id])), forKey: hiddenKey)
        }
    }

    private var hiddenPhotoIDs: Set<String> { Set(defaults.stringArray(forKey: hiddenPhotosKey) ?? []) }

    private var hiddenAlbumIDs: Set<String> { Set(defaults.stringArray(forKey: hiddenKey) ?? []) }

    private func unhide(_ id: String) {
        defaults.set(Array(hiddenAlbumIDs.subtracting([id])), forKey: hiddenKey)
    }
}

extension FriendsStore {
    static var preview: FriendsStore { FriendsStore(defaults: UserDefaults(suiteName: "preview") ?? .standard) }
}
