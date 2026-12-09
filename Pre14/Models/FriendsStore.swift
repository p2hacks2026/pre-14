import Foundation
import SwiftUI

/// 友達（アルバム）の一覧と、画面からの操作。
/// - 本物: Firestoreの `albums`（招待で作ったもの）。写真は、`AppConfig.photoUploadEnabled` が true になるまで端末内だけ。
/// - 仮: サンプルの友達、リマインダー設定（端末内だけ）。
@MainActor
final class FriendsStore: ObservableObject {
    @Published private(set) var friends: [Friend] = []
    /// 写真を送れなかったときのメッセージ（画面で出したら nil に戻す）。
    @Published var sendError: String?

    private let hiddenKey = "hiddenAlbumIDs"
    private let hiddenPhotosKey = "hiddenPhotoIDs"
    private var lastPhotoLoad: [String: Date] = [:]
    private static let photoLoadInterval: TimeInterval = 60
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        friends = AppConfig.showSampleFriends ? Friend.samples : []
    }

    func friend(id: String) -> Friend? { friends.first { $0.id == id } }

    // MARK: Firestoreから読む

    /// 自分が入っているアルバムを読み込み、相手のプロフィールを取って友達にする。
    func reload(myUID: String) {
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
                    let friend = Friend(
                        id: album.id, uid: otherUID,
                        name: profile?.name ?? "友達", publicID: profile?.publicID ?? "",
                        location: profile?.location ?? "", zodiacSign: profile?.zodiacSign ?? "",
                        mbti: profile?.mbti ?? "", bio: profile?.bio ?? "",
                        colors: Self.colors(for: album.id), metAt: album.metAt,
                        lastUpdatedAt: album.lastUpdatedAt ?? album.metAt
                    )
                    self?.upsert(friend)
                    self?.loadRemotePhotos(friend: friend, myUID: myUID)
                }
            }
        }
    }

    /// 同じアルバムが既にあれば、端末内の写真や設定を残したまま、プロフィールだけ更新する。
    func upsert(_ friend: Friend) {
        if let index = friends.firstIndex(where: { $0.id == friend.id }) {
            var updated = friend
            updated.photos = friends[index].photos
            updated.reminderOn = friends[index].reminderOn
            updated.reminderDays = friends[index].reminderDays
            updated.found = friends[index].found
            updated.foundBy = friends[index].foundBy
            updated.receivedWords = friends[index].receivedWords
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

    private func loadRemotePhotos(friend: Friend, myUID: String) {
        guard let friendUID = friend.uid else { return }
        FirestoreRepository.fetchPhotos(in: friend.id) { [weak self] result in
            guard case .success(let remotePhotos) = result else { return }
            Task { @MainActor in
                guard let self, let index = self.friends.firstIndex(where: { $0.id == friend.id }) else { return }
                let remoteAlbumPhotos = remotePhotos.map { photo in
                    AlbumPhoto(
                        id: photo.id,
                        colors: friend.colors,
                        image: nil,
                        takenAt: photo.capturedAt,
                        isFirstMeeting: photo.isFirstMeeting,
                        milestone: nil,
                        goodPoints: photo.goodPoints
                    )
                }
                self.friends[index].photos = remoteAlbumPhotos
                self.friends[index].found = remoteAlbumPhotos.reduce(0) {
                    $0 + ($1.goodPoints[myUID] == nil ? 0 : 1)
                }
                let received = remoteAlbumPhotos.compactMap { $0.goodPoints[friendUID] }
                self.friends[index].foundBy = received.count
                self.friends[index].receivedWords = received
            }
        }
    }


    /// どの段階で失敗したかが分かるよう、権限エラーなどに段階名を付ける（招待の期限切れなどは、そのまま出す）。
    nonisolated private static func step(_ name: String, _ error: Error) -> Error {
        if error is InviteError { return error }
        return StepError(step: name, underlying: error)
    }

    private struct StepError: LocalizedError {
        let step: String
        let underlying: Error
        var errorDescription: String? { "\(step)ところで失敗: \(underlying.localizedDescription)" }
    }

    /// 招待を受けて、アルバムを作り（または取得して）友達に加える。成功すると、友達のIDを返す。
    func acceptInvite(token: String, myUID: String, completion: @escaping (Result<String, Error>) -> Void) {
        InviteRepository.accept(token: token) { result in
            switch result {
            case .failure(let error):
                completion(.failure(Self.step("招待を使う", error)))
            case .success(let inviterUID):
                FirestoreRepository.createOrGetAlbum(for: myUID, and: inviterUID, metAt: Date()) { albumResult in
                    switch albumResult {
                    case .failure(let error):
                        completion(.failure(Self.step("アルバムを作る", error)))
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

    // MARK: 写真・いいところ

    /// 「はじめましての1枚」を相手のいいところと一緒に送る。
    func sendFirstPhoto(_ image: UIImage, goodPoint: String, to friendID: String, myUID: String?) {
        addPhoto(image, to: friendID, myUID: myUID, word: goodPoint)
    }

    /// 写真を足す（Figma 15〜18 の流れの最後）。撮った順に後ろへ足す（先頭は「はじめましての1枚」のまま）。
    func addPhoto(_ image: UIImage, to friendID: String, myUID: String?, word: String? = nil) {
        guard let index = friends.firstIndex(where: { $0.id == friendID }) else { return }
        let now = Date()
        let friend = friends[index]
        var goodPoints: [String: String] = [:]
        if let myUID, let word {
            goodPoints[myUID] = word
        }
        let photo = AlbumPhoto(
            id: UUID().uuidString.lowercased(),
            colors: friend.colors, image: image, takenAt: now,
            isFirstMeeting: friend.photos.isEmpty,
            milestone: friend.milestoneLabel(at: now),
            word: word,
            goodPoints: goodPoints
        )
        friends[index].photos.append(photo)
        if word != nil { friends[index].found += 1 }   // 「！ 見つけた」に数える（端末内だけの数）
        friends[index].lastUpdatedAt = now

        guard AppConfig.photoUploadEnabled, let myUID, let jpeg = image.jpegData(compressionQuality: 0.85) else { return }
        let localID = photo.id
        FirestoreRepository.postPhotos([
            PhotoUploadInput(id: localID, jpegData: jpeg, capturedAt: now, goodPoint: word)
        ], to: friendID, postedByUID: myUID) { [weak self] result in
            Task { @MainActor in
                switch result {
                case .failure(let error):
                    print("写真の投稿に失敗: \(error)")
                    // 失敗した写真は端末内から外す（撮り直したときに重複しないように）
                    if let self, let f = self.friends.firstIndex(where: { $0.id == friendID }),
                       let p = self.friends[f].photos.firstIndex(where: { $0.id == localID }) {
                        if self.friends[f].photos[p].word != nil { self.friends[f].found = max(0, self.friends[f].found - 1) }
                        self.friends[f].photos.remove(at: p)
                    }
                    self?.sendError = "写真を送れませんでした。通信を確認して、もう一度撮ってください。"
                case .success:
                    break   // 端末内の写真は最初からFirestoreと同じIDなので、入れ替えは要らない
                }
            }
        }
    }

    /// アルバムの写真と、2人が書いたいいところをFirestore／Storageから読み込み、端末にない写真を足す。
    func loadPhotos(friendID: String, myUID: String) {
        guard AppConfig.photoUploadEnabled, !friendID.hasPrefix("sample-") else { return }
        // 通信量を抑える：同じアルバムは、前の読み込みから1分あけてから読む
        if let last = lastPhotoLoad[friendID], Date().timeIntervalSince(last) < Self.photoLoadInterval { return }
        lastPhotoLoad[friendID] = Date()
        FirestoreRepository.fetchPhotos(in: friendID) { [weak self] result in
            guard case .success(let remote) = result else {
                if case .failure(let error) = result { print("写真の読み込みに失敗: \(error)") }
                return
            }
            for photo in remote {
                let mine = photo.goodPoints[myUID]
                let theirs = photo.goodPoints.first { $0.key != myUID }?.value
                Task { @MainActor in self?.applyRemote(photo, mine: mine, theirs: theirs, friendID: friendID) }
            }
        }
    }

    private func applyRemote(_ photo: Photo, mine: String?, theirs: String?, friendID: String) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }),
              !hiddenPhotoIDs.contains(photo.id) else { return }
        if let p = friends[f].photos.firstIndex(where: { $0.id == photo.id }) {
            friends[f].photos[p].word = mine
            friends[f].photos[p].friendWord = theirs
            return
        }
        PhotoStorageRepository.download(imagePath: photo.imagePath) { [weak self] result in
            guard case .success(let data) = result, let image = UIImage(data: data) else { return }
            Task { @MainActor in
                guard let self, let f = self.friends.firstIndex(where: { $0.id == friendID }),
                      !self.friends[f].photos.contains(where: { $0.id == photo.id }) else { return }
                var local = AlbumPhoto(
                    id: photo.id, colors: self.friends[f].colors, image: image, takenAt: photo.capturedAt,
                    isFirstMeeting: photo.isFirstMeeting, word: mine
                )
                local.friendWord = theirs
                self.friends[f].photos.append(local)
                self.recountFound(friendIndex: f)
            }
        }
    }

    /// ！＝自分が書いた数、¡＝相手が書いた数。
    private func recountFound(friendIndex f: Int) {
        let photos = friends[f].photos
        friends[f].found = photos.filter { $0.word != nil }.count
        friends[f].foundBy = photos.filter { $0.friendWord != nil }.count
        friends[f].receivedWords = photos.compactMap(\.friendWord)
    }

    /// 写真に自分のいいところ（！）を1つ書く。1枚につき1回だけ。すでに書いていたら何もしない。
    func addMyWord(_ text: String, photoID: String, friendID: String, myUID: String?) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }),
              let p = friends[f].photos.firstIndex(where: { $0.id == photoID }),
              friends[f].photos[p].word == nil else { return }
        let trimmed = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(12))
        guard !trimmed.isEmpty else { return }
        friends[f].photos[p].word = trimmed
        recountFound(friendIndex: f)
        guard AppConfig.photoUploadEnabled, !friendID.hasPrefix("sample-"), let myUID else { return }
        PhotoRepository.addGoodPoint(trimmed, photoID: photoID, in: friendID, byUID: myUID) { [weak self] result in
            guard case .failure(let error) = result else { return }
            print("いいところの保存に失敗: \(error)")
            Task { @MainActor in
                guard let self, let f = self.friends.firstIndex(where: { $0.id == friendID }),
                      let p = self.friends[f].photos.firstIndex(where: { $0.id == photoID }) else { return }
                self.friends[f].photos[p].word = nil   // 書き直せるように戻す
                self.recountFound(friendIndex: f)
                self.sendError = "いいところを送れませんでした。通信を確認して、もう一度書いてください。"
            }
        }
    }

    func deletePhoto(photoID: String, friendID: String) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }) else { return }
        friends[f].photos.removeAll { $0.id == photoID }
        // Firestore／Storageの削除ができるまでは、この端末で非表示にして、読み込み直しで戻らないようにする
        defaults.set(Array(hiddenPhotoIDs.union([photoID])), forKey: hiddenPhotosKey)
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
