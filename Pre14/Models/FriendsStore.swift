import FirebaseFirestore
import Foundation
import SwiftUI

/// 友達（アルバム）の一覧と、画面からの操作。
/// - 本物: Firestoreの `albums`（招待で作ったもの）。写真は、`AppConfig.photoUploadEnabled` が true になるまで端末内だけ。
/// - 仮: リマインダー設定（端末内だけ）。サンプルの友達は `showSamples` のとき（プレビュー用）だけ。
@MainActor
final class FriendsStore: ObservableObject {
    @Published private(set) var friends: [Friend] = []
    /// 写真を送れなかったときのメッセージ（画面で出したら nil に戻す）。
    @Published var sendError: String?
    /// 友達のアイコン写真（友達ID → 画像）。相手のプロフィールに `iconURL` があるときだけ読み込む。
    @Published private(set) var icons: [String: UIImage] = [:]
    /// 友達のプロフィールに並べる、その友達がもらった言葉すべて（友達ID → 言葉）。ほかの人からのものも含む。
    @Published private(set) var profileWords: [String: [String]] = [:]

    private let hiddenKey = "hiddenAlbumIDs"
    private let hiddenPhotosKey = "hiddenPhotoIDs"
    private var lastPhotoLoad: [String: Date] = [:]
    private var lastWordsLoad: [String: Date] = [:]
    private static let photoLoadInterval: TimeInterval = 60
    private let defaults: UserDefaults
    private var photoListeners: [String: ListenerRegistration] = [:]
    private var iconSources: [String: String] = [:]   // 友達ID → 読み込み済みの iconURL
    private var iconLoading: Set<String> = []          // 読み込み中の友達ID
    private let iconURLsKey = "friendIconURLs"          // 相手のUID → 端末に保存した iconURL
    private let publishedWordsKey = "publishedWordIDs"  // 相手のプロフィールに足し終えた「友達ID_写真ID」
    private var myUID: String?
    /// 自分が入っているアルバムの見張り。招待した側にも、相手が招待を使った（アルバムができた）ことが届く。
    private var albumListener: ListenerRegistration?
    private var knownAlbumIDs: Set<String>?
    private var watchedUID: String?
    private var foundSyncTask: Task<Void, Never>?
    private lazy var publishedWordIDs = Set(defaults.stringArray(forKey: publishedWordsKey) ?? [])
    private var publishingWordIDs: Set<String> = []     // 足している最中の「友達ID_写真ID」

    init(defaults: UserDefaults = .standard, showSamples: Bool = AppConfig.showSampleFriends) {
        self.defaults = defaults
        friends = showSamples ? Friend.samples : []
    }

    func friend(id: String) -> Friend? { friends.first { $0.id == id } }

    /// 友達のアイコン写真。まだ読み込めていない・アイコンがないときは nil（頭文字を出す）。
    func icon(for friendID: String) -> Image? {
        icons[friendID].map { Image(uiImage: $0) }
    }

    private static var iconDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("friend-icons", isDirectory: true)
    }

    /// 友達のアイコンを読み込む。同じ `iconURL` は、端末に保存した写真を使い、ダウンロードは1回だけ。
    private func loadIcon(friendID: String, uid: String, iconURL: String?) {
        guard let iconURL, iconSources[friendID] != iconURL, !iconLoading.contains(friendID) else { return }
        let file = Self.iconDirectory.appendingPathComponent("\(uid).jpg")
        let saved = defaults.dictionary(forKey: iconURLsKey) as? [String: String] ?? [:]
        if saved[uid] == iconURL, let data = try? Data(contentsOf: file), let image = UIImage(data: data) {
            icons[friendID] = image
            iconSources[friendID] = iconURL
            return
        }
        iconLoading.insert(friendID)
        UserProfileRepository.downloadIcon(uid: uid) { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                self.iconLoading.remove(friendID)
                guard case .success(let data) = result, let image = UIImage(data: data) else { return }
                try? FileManager.default.createDirectory(at: Self.iconDirectory, withIntermediateDirectories: true)
                try? data.write(to: file, options: .atomic)
                var latest = self.defaults.dictionary(forKey: self.iconURLsKey) as? [String: String] ?? [:]
                latest[uid] = iconURL
                self.defaults.set(latest, forKey: self.iconURLsKey)
                self.icons[friendID] = image
                self.iconSources[friendID] = iconURL
            }
        }
    }

    // MARK: 友達について数える数（友達のプロフィールとホームのカードで、同じ数を出す）

    /// その友達がもらった言葉すべて（ほかの友達からのものも含む。写真は見えない）。
    /// 読み込めるまでは、自分が書いた言葉だけ。サンプルの友達は、決まった言葉。
    func receivedWords(of friend: Friend) -> [String] {
        profileWords[friend.id]
            ?? (friend.uid == nil ? friend.receivedWords : friend.photos.compactMap(\.word))
    }

    /// ！ 見つけた：この友達が書いた言葉の累計（自分以外の相手に書いたものも含む）。まだ分からないときは、自分に書いてくれた数。
    func foundCount(of friend: Friend) -> Int {
        friend.uid == nil ? friend.found : (friend.totalFound ?? friend.foundBy)
    }

    /// ¡ 見つけられた：この友達がもらった言葉の数（プロフィールの丸と同じ）。
    func foundByCount(of friend: Friend) -> Int {
        friend.uid == nil ? friend.foundBy : receivedWords(of: friend).count
    }

    // MARK: プロフィールの「もらった言葉」

    /// 友達がもらった言葉すべて（ほかの友達からのものも含む）を読む。写真は見えず、言葉だけ。
    /// ホームの読み込みでは、同じ友達を1分あけてから読む（`force` が true のプロフィールを開いたときは、すぐ読む）。
    func loadProfileWords(friendID: String, force: Bool = true) {
        guard AppConfig.photoUploadEnabled, !friendID.hasPrefix("sample-"),
              let uid = friend(id: friendID)?.uid else { return }
        if !force, let last = lastWordsLoad[friendID], Date().timeIntervalSince(last) < Self.photoLoadInterval { return }
        lastWordsLoad[friendID] = Date()
        ReceivedWordRepository.fetch(for: uid) { [weak self] result in
            switch result {
            case .failure(let error):
                print("もらった言葉の読み込みに失敗: \(error)")
            case .success(let words):
                Task { @MainActor in self?.profileWords[friendID] = words }
            }
        }
    }

    /// 自分が写真に書いた言葉を、相手のプロフィールの「もらった言葉」に足す。足し終えたものは、2回目以降は何もしない。
    private func publishWord(_ word: String, photoID: String, friendID: String, myUID: String) {
        guard AppConfig.photoUploadEnabled, !friendID.hasPrefix("sample-"),
              let otherUID = friend(id: friendID)?.uid else { return }
        let key = "\(friendID)_\(photoID)"
        guard !publishedWordIDs.contains(key), !publishingWordIDs.contains(key) else { return }
        publishingWordIDs.insert(key)
        ReceivedWordRepository.publish(
            word: word, photoID: photoID, albumID: friendID, toUID: otherUID, fromUID: myUID
        ) { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                self.publishingWordIDs.remove(key)
                switch result {
                case .success:
                    self.publishedWordIDs.insert(key)
                    self.defaults.set(Array(self.publishedWordIDs), forKey: self.publishedWordsKey)
                case .failure(let error):
                    print("もらった言葉の公開に失敗: \(error)")   // 次の読み込みでやり直す
                }
            }
        }
    }

    // MARK: Firestoreから読む

    /// 自分が入っているアルバムを読み込み、相手のプロフィールを取って友達にする。
    func reload(myUID: String) {
        self.myUID = myUID
        watchAlbums(myUID: myUID)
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

    /// 自分が入っているアルバムが増えたら、一覧を読み直す（招待した側が、手動で更新しなくても友達を見られる）。
    /// 最初の読み込みでは読み直さない。写真の追加などでアルバムが更新されたときも、増えたときだけ反応する。
    private func watchAlbums(myUID: String) {
        guard watchedUID != myUID else { return }
        albumListener?.remove()
        watchedUID = myUID
        knownAlbumIDs = nil
        albumListener = Firebase.db.collection("albums")
            .whereField("memberUIDs", arrayContains: myUID)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let snapshot, error == nil else { return }
                let ids = Set(snapshot.documents.map(\.documentID))
                Task { @MainActor in
                    guard let self, self.watchedUID == myUID else { return }
                    defer { self.knownAlbumIDs = ids }
                    guard let known = self.knownAlbumIDs, !ids.subtracting(known).isEmpty else { return }
                    self.reload(myUID: myUID)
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
                    self?.applyFriend(
                        albumID: album.id, otherUID: otherUID, profile: profile,
                        metAt: album.metAt, lastUpdatedAt: album.lastUpdatedAt ?? album.metAt
                    )
                    self?.loadPhotos(friendID: album.id, myUID: myUID)
                    self?.loadProfileWords(friendID: album.id, force: false)   // ホームのカードの ¡ を、プロフィールと同じ数にする
                }
            }
        }
    }

    /// アルバムと相手のプロフィールから友達を作って（または更新して）一覧に入れる。
    /// プロフィールがまだ読めない（相手が保存前）ときは、仮の名前で作る。すでにいる友達の名前などは消さない。
    private func applyFriend(albumID: String, otherUID: String, profile: UserProfile?, metAt: Date, lastUpdatedAt: Date) {
        guard profile != nil || !friends.contains(where: { $0.id == albumID }) else { return }
        upsert(Friend(
            id: albumID, uid: otherUID,
            name: profile?.name ?? "友達", publicID: profile?.publicID ?? "",
            location: profile?.location ?? "", zodiacSign: profile?.zodiacSign ?? "",
            mbti: profile?.mbti ?? "", bio: profile?.bio ?? "", iconURL: profile?.iconURL,
            colors: Self.colors(for: albumID), metAt: metAt, lastUpdatedAt: lastUpdatedAt,
            totalFound: profile?.foundCount
        ))
        loadIcon(friendID: albumID, uid: otherUID, iconURL: profile?.iconURL)
    }

    /// 友達のプロフィールを、もう一度読んで直す（仮の名前の直し、書いた言葉の累計の更新）。
    func refreshProfile(friendID: String) {
        guard let uid = friend(id: friendID)?.uid else { return }
        FirestoreRepository.fetchUserProfile(uid: uid) { [weak self] result in
            guard case .success(let profile?) = result else { return }
            Task { @MainActor in
                guard let self, let i = self.friends.firstIndex(where: { $0.id == friendID }) else { return }
                self.friends[i].name = profile.name
                self.friends[i].publicID = profile.publicID ?? ""
                self.friends[i].location = profile.location ?? ""
                self.friends[i].zodiacSign = profile.zodiacSign ?? ""
                self.friends[i].mbti = profile.mbti ?? ""
                self.friends[i].bio = profile.bio ?? ""
                self.friends[i].iconURL = profile.iconURL
                self.friends[i].totalFound = profile.foundCount
                self.loadIcon(friendID: friendID, uid: uid, iconURL: profile.iconURL)
            }
        }
    }

    /// 自分が書いた言葉の累計（全部の友達ぶん）を、自分のプロフィールに保存する。友達のプロフィールの「！ 見つけた」になる。
    /// 数が変わってから2秒あけて、変わったときだけ書く。
    private func syncFoundTotal() {
        guard AppConfig.photoUploadEnabled, let myUID else { return }
        let key = "syncedFoundTotal_\(myUID)"
        foundSyncTask?.cancel()
        foundSyncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled, let self else { return }
            let total = self.friends.filter { $0.uid != nil }.reduce(0) { $0 + $1.found }
            guard self.defaults.object(forKey: key) as? Int != total else { return }
            UserProfileRepository.setFoundCount(total, uid: myUID) { [weak self] result in
                switch result {
                case .failure(let error):
                    print("書いた言葉の累計の保存に失敗: \(error)")   // 次に数が変わったときにやり直す
                case .success:
                    Task { @MainActor in self?.defaults.set(total, forKey: key) }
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
                        // 出会った日などは、すでにあるアルバムの値を使う（読めないときだけ今の日時）
                        FirestoreRepository.fetchAlbums(for: myUID) { albumsResult in
                            let album = (try? albumsResult.get())?.first { $0.id == albumID }
                            FirestoreRepository.fetchUserProfile(uid: inviterUID) { profileResult in
                                Task { @MainActor in
                                    let profile = try? profileResult.get()
                                    let metAt = album?.metAt ?? Date()
                                    self.applyFriend(
                                        albumID: albumID, otherUID: inviterUID, profile: profile,
                                        metAt: metAt, lastUpdatedAt: album?.lastUpdatedAt ?? metAt
                                    )
                                    self.unhide(albumID)
                                    completion(.success(albumID))
                                    if profile == nil {
                                        // 相手のプロフィールがまだ保存されていないときは、少し待ってもう一度読む
                                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                                        self.refreshProfile(friendID: albumID)
                                    }
                                }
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
        if word != nil {
            friends[index].found += 1   // 「！ 見つけた」に数える
            syncFoundTotal()
        }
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
                    // 端末内の写真は最初からFirestoreと同じIDなので、入れ替えは要らない
                    if let word { self?.publishWord(word, photoID: localID, friendID: friendID, myUID: myUID) }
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
                Task { @MainActor in self?.applyRemote(photo, mine: mine, theirs: theirs, friendID: friendID, myUID: myUID) }
            }
        }
    }

    /// アルバムの写真をリアルタイムで受け取る。アルバム画面を開いている間だけ使う。
    func startListeningPhotos(friendID: String, myUID: String) {
        guard AppConfig.photoUploadEnabled, !friendID.hasPrefix("sample-"),
              photoListeners[friendID] == nil else { return }
        photoListeners[friendID] = FirestoreRepository.listenPhotos(in: friendID) { [weak self] result in
            switch result {
            case .failure(let error):
                print("写真の購読に失敗: \(error)")
            case .success(let remote):
                Task { @MainActor in
                    for photo in remote {
                        let mine = photo.goodPoints[myUID]
                        let theirs = photo.goodPoints.first { $0.key != myUID }?.value
                        self?.applyRemote(photo, mine: mine, theirs: theirs, friendID: friendID, myUID: myUID)
                    }
                }
            }
        }
    }

    func stopListeningPhotos(friendID: String) {
        photoListeners.removeValue(forKey: friendID)?.remove()
    }

    private func applyRemote(_ photo: Photo, mine: String?, theirs: String?, friendID: String, myUID: String) {
        guard let f = friends.firstIndex(where: { $0.id == friendID }),
              !hiddenPhotoIDs.contains(photo.id) else { return }
        if let mine { publishWord(mine, photoID: photo.id, friendID: friendID, myUID: myUID) }
        if let p = friends[f].photos.firstIndex(where: { $0.id == photo.id }) {
            friends[f].photos[p].word = mine
            friends[f].photos[p].friendWord = theirs
            friends[f].photos[p].goodPoints = photo.goodPoints
            recountFound(friendIndex: f)
            return
        }
        PhotoStorageRepository.download(imagePath: photo.imagePath) { [weak self] result in
            guard case .success(let data) = result, let image = UIImage(data: data) else { return }
            Task { @MainActor in
                guard let self, let f = self.friends.firstIndex(where: { $0.id == friendID }),
                      !self.friends[f].photos.contains(where: { $0.id == photo.id }) else { return }
                var local = AlbumPhoto(
                    id: photo.id, colors: self.friends[f].colors, image: image, takenAt: photo.capturedAt,
                    isFirstMeeting: photo.isFirstMeeting, word: mine, goodPoints: photo.goodPoints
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
        syncFoundTotal()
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
            guard case .failure(let error) = result else {
                Task { @MainActor in self?.publishWord(trimmed, photoID: photoID, friendID: friendID, myUID: myUID) }
                return
            }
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
        if let removed = friends[f].photos.first(where: { $0.id == photoID }) {
            // 数え直さず、消した写真ぶんだけ引く（サンプルの友達の固定の数も壊さない）
            if removed.word != nil {
                friends[f].found = max(0, friends[f].found - 1)
                syncFoundTotal()
            }
            if let theirs = removed.friendWord {
                friends[f].foundBy = max(0, friends[f].foundBy - 1)
                if let i = friends[f].receivedWords.firstIndex(of: theirs) { friends[f].receivedWords.remove(at: i) }
            }
        }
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
    static var preview: FriendsStore { FriendsStore(defaults: UserDefaults(suiteName: "preview") ?? .standard, showSamples: true) }
}
