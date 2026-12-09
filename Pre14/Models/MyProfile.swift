import FirebaseAuth
import Foundation
import UIKit

/// 自分のプロフィール（端末に保存する分）。Firestoreの `users/{uid}` には `UserProfile` として保存する。
struct MyProfile: Codable, Equatable {
    var name = ""
    var publicID = ""
    var location = ""
    var zodiacSign = ""   // 空 = 未選択
    var mbti = ""         // 空 = 未選択
    var bio = ""
    /// Storageに上げたアイコン写真のURL。nil = まだ上げていない（端末内だけ、またはアイコンなし）。
    var iconURL: String?

    static let nameMaxLength = 20
    static let idMaxLength = 20
    static let idAllowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")

    var initial: String { String(name.trimmingCharacters(in: .whitespaces).prefix(1)) }

    var isNameValid: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return !trimmed.isEmpty && trimmed.count <= Self.nameMaxLength
    }

    /// ルールは `PublicIDPolicy`（5〜20文字の英数字・ピリオド・アンダースコア・ハイフン）。
    var isIDValid: Bool { PublicIDPolicy.isValid(publicID) }

    var isValid: Bool { isNameValid && isIDValid }

    /// Firestoreの `users/{uid}` 用に変換する。空の任意項目は nil（null で保存）にする。
    func firestoreProfile(uid: String) -> UserProfile {
        func orNil(_ value: String) -> String? {
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
        return UserProfile(
            id: uid,
            name: name.trimmingCharacters(in: .whitespaces),
            iconURL: iconURL,
            publicID: orNil(publicID),
            zodiacSign: orNil(zodiacSign),
            mbti: orNil(mbti),
            location: orNil(location),
            bio: orNil(bio)
        )
    }
}

enum Zodiac {
    static let all = [
        "おひつじ座", "おうし座", "ふたご座", "かに座", "しし座", "おとめ座",
        "てんびん座", "さそり座", "いて座", "やぎ座", "みずがめ座", "うお座",
    ]
}

enum MBTI {
    static let all = [
        "INTJ", "INTP", "ENTJ", "ENTP",
        "INFJ", "INFP", "ENFJ", "ENFP",
        "ISTJ", "ISFJ", "ESTJ", "ESFJ",
        "ISTP", "ISFP", "ESTP", "ESFP",
    ]
}

/// プロフィールの保存先。nil = まだ「はじめての設定」を終えていない。
@MainActor
final class ProfileStore: ObservableObject {
    @Published private(set) var profile: MyProfile?
    /// アイコン写真（Figma「21 アイコン写真の変更」）。nil = イニシャルとグラデーションで表示。
    /// 端末にも保存する。`AppConfig.photoUploadEnabled` が true のときは、Storageにも上げて `users/{uid}.iconURL` に入れる。
    @Published private(set) var icon: UIImage?

    private let key = "userProfile"
    private let defaults: UserDefaults
    /// アイコン写真の保存先。nil（プレビュー）のときはファイルに書かない。
    private let iconURL: URL?

    init(defaults: UserDefaults = .standard, iconURL: URL? = ProfileStore.defaultIconURL) {
        self.defaults = defaults
        self.iconURL = iconURL
        if let data = defaults.data(forKey: key) {
            profile = try? JSONDecoder().decode(MyProfile.self, from: data)
        }
        if let iconURL, let data = try? Data(contentsOf: iconURL) {
            icon = UIImage(data: data)
        }
    }

    nonisolated static var defaultIconURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("myIcon.jpg")
    }

    /// アイコン写真を変えて、端末に保存する。
    func setIcon(_ image: UIImage?) {
        icon = image
        guard let iconURL else { return }
        if let image, let data = image.jpegData(compressionQuality: 0.85) {
            try? FileManager.default.createDirectory(at: iconURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: iconURL, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: iconURL)
        }
    }

    /// 匿名ログインのUID。ログイン前は nil。
    var uid: String? { Firebase.auth.currentUser?.uid }

    /// Firestoreに保存して、成功したら端末にも保存する。IDが使われている場合などは `failure` を返す。
    /// `newIcon` を渡すと、先にアイコン写真をStorageへ上げ、そのURLをプロフィールに入れてから保存する
    /// （`AppConfig.photoUploadEnabled` が false の間は上げない）。
    func save(_ profile: MyProfile, newIcon: UIImage? = nil, completion: @escaping (Result<Void, Error>) -> Void) {
        withUID { [weak self] result in
            switch result {
            case .failure(let error):
                Task { @MainActor in completion(.failure(error)) }
            case .success(let uid):
                Self.uploadIconIfNeeded(newIcon, uid: uid) { uploaded in
                    switch uploaded {
                    case .failure(let error):
                        Task { @MainActor in completion(.failure(error)) }
                    case .success(let iconURL):
                        var profile = profile
                        if let iconURL { profile.iconURL = iconURL }
                        FirestoreRepository.saveUserProfile(profile.firestoreProfile(uid: uid)) { saved in
                            Task { @MainActor in
                                if case .success = saved { self?.keepLocally(profile) }
                                completion(saved)
                            }
                        }
                    }
                }
            }
        }
    }

    /// アイコン写真をStorageへ上げて、URLを返す。上げないとき（写真なし・スイッチがオフ）は nil。
    private nonisolated static func uploadIconIfNeeded(
        _ image: UIImage?,
        uid: String,
        completion: @escaping (Result<String?, Error>) -> Void
    ) {
        guard AppConfig.photoUploadEnabled, let image else {
            completion(.success(nil))
            return
        }
        UserProfileRepository.uploadIcon(image, uid: uid) { result in
            completion(result.map { Optional($0) })
        }
    }

    /// 起動時に、端末のプロフィールをもう一度Firestoreへ送る（前回の保存に失敗していた場合のため）。
    /// アイコン写真がまだStorageに上がっていなければ、ここで上げる。
    func syncToFirestore() {
        guard let profile else { return }
        let pendingIcon = profile.iconURL == nil ? icon : nil
        save(profile, newIcon: pendingIcon) { result in
            if case .failure(let error) = result {
                print("プロフィールのFirestore保存に失敗: \(error)")
            }
        }
    }

    private func keepLocally(_ profile: MyProfile) {
        self.profile = profile
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: key)
        }
    }

    /// UIDを取得して実行する。匿名ログインが終わっていなければ、ここでログインする。
    func withUID(_ action: @escaping (Result<String, Error>) -> Void) {
        if let uid = Firebase.auth.currentUser?.uid {
            action(.success(uid))
            return
        }
        Firebase.auth.signInAnonymously { result, error in
            if let uid = result?.user.uid {
                action(.success(uid))
            } else {
                action(.failure(error ?? FirestoreRepositoryError.authenticationRequired))
            }
        }
    }
}

extension ProfileStore {
    /// Xcodeのプレビュー用（保存先を本番と分け、サンプルのプロフィールを入れてある）。
    static var preview: ProfileStore {
        let store = ProfileStore(defaults: UserDefaults(suiteName: "preview") ?? .standard, iconURL: nil)
        store.keepLocally(MyProfile(name: "なお", publicID: "nao0701", location: "函館市", zodiacSign: "かに座", mbti: "ENFP", bio: "よろしくね！"))
        return store
    }
}
