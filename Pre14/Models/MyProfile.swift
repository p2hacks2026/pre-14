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
    /// Storageへのアップロードは `AppConfig.photoUploadEnabled` と同じく保留中なので、いまは端末内だけ。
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
    func save(_ profile: MyProfile, completion: @escaping (Result<Void, Error>) -> Void) {
        withUID { [weak self] result in
            switch result {
            case .failure(let error):
                Task { @MainActor in completion(.failure(error)) }
            case .success(let uid):
                FirestoreRepository.saveUserProfile(profile.firestoreProfile(uid: uid)) { saved in
                    Task { @MainActor in
                        if case .success = saved { self?.keepLocally(profile) }
                        completion(saved)
                    }
                }
            }
        }
    }

    /// 起動時に、端末のプロフィールをもう一度Firestoreへ送る（前回の保存に失敗していた場合のため）。
    func syncToFirestore() {
        guard let profile else { return }
        withUID { result in
            guard case .success(let uid) = result else { return }
            FirestoreRepository.saveUserProfile(profile.firestoreProfile(uid: uid)) { saved in
                if case .failure(let error) = saved {
                    print("プロフィールのFirestore保存に失敗: \(error)")
                }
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
