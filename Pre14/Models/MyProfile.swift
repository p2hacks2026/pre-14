import FirebaseAuth
import Foundation

/// 自分のプロフィール。いまは端末内（UserDefaults）に保存するだけ。Firestoreへの保存は別タスク。
struct MyProfile: Codable, Equatable {
    var name = ""
    var userID = ""
    var location = ""
    var zodiac = ""   // 空 = 未選択
    var mbti = ""     // 空 = 未選択
    var bio = ""

    static let nameMaxLength = 20
    static let idLengthRange = 3...20
    static let idAllowed = Set("abcdefghijklmnopqrstuvwxyz0123456789_")

    var initial: String { String(name.trimmingCharacters(in: .whitespaces).prefix(1)) }

    var isNameValid: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return !trimmed.isEmpty && trimmed.count <= Self.nameMaxLength
    }

    /// 英小文字・数字・アンダースコアの3〜20文字。重複チェックはFirestore導入後に追加する。
    var isIDValid: Bool {
        Self.idLengthRange.contains(userID.count) && userID.allSatisfy { Self.idAllowed.contains($0) }
    }

    var isValid: Bool { isNameValid && isIDValid }
}

extension MyProfile {
    /// Firestoreの `users/{uid}` 用に変換する。空の任意項目は nil（null で保存）にする。
    func firestoreProfile(uid: String) -> UserProfile {
        func orNil(_ value: String) -> String? {
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
        return UserProfile(
            id: uid,
            name: name.trimmingCharacters(in: .whitespaces),
            userID: orNil(userID),
            location: orNil(location),
            zodiac: orNil(zodiac),
            mbti: orNil(mbti),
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

    private let key = "userProfile"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key) {
            profile = try? JSONDecoder().decode(MyProfile.self, from: data)
        }
    }

    /// 端末に保存し、Firestoreにも保存する。
    func save(_ profile: MyProfile) {
        self.profile = profile
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: key)
        }
        syncToFirestore()
    }

    /// Firestoreの `users/{uid}` に、端末のプロフィールを書き込む。失敗しても端末内には残るので、
    /// 次回起動時にもう一度試す（ContentViewから呼ぶ）。
    func syncToFirestore() {
        guard let profile else { return }
        ensureSignedIn { uid in
            FirestoreRepository.saveUserProfile(profile.firestoreProfile(uid: uid)) { result in
                if case .failure(let error) = result {
                    print("プロフィールのFirestore保存に失敗: \(error)")
                }
            }
        }
    }

    /// 匿名ログインが終わっていなければ、ここでログインしてから実行する。
    private func ensureSignedIn(_ action: @escaping (String) -> Void) {
        if let uid = Firebase.auth.currentUser?.uid {
            action(uid)
            return
        }
        Firebase.auth.signInAnonymously { result, error in
            if let uid = result?.user.uid {
                action(uid)
            } else {
                print("匿名ログインに失敗: \(String(describing: error))")
            }
        }
    }
}

extension ProfileStore {
    /// Xcodeのプレビュー用（保存先を本番と分け、サンプルのプロフィールを入れてある）。
    static var preview: ProfileStore {
        let store = ProfileStore(defaults: UserDefaults(suiteName: "preview") ?? .standard)
        store.save(MyProfile(name: "なお", userID: "nao0701", location: "函館市", zodiac: "かに座", mbti: "ENFP", bio: "よろしくね！"))
        return store
    }
}
