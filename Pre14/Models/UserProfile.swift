import Foundation

/// 自分のプロフィール。いまは端末内（UserDefaults）に保存するだけ。Firestoreへの保存は別タスク。
struct UserProfile: Codable, Equatable {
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
    @Published private(set) var profile: UserProfile?

    private let key = "userProfile"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key) {
            profile = try? JSONDecoder().decode(UserProfile.self, from: data)
        }
    }

    func save(_ profile: UserProfile) {
        self.profile = profile
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: key)
        }
    }
}

extension ProfileStore {
    /// Xcodeのプレビュー用（保存先を本番と分け、サンプルのプロフィールを入れてある）。
    static var preview: ProfileStore {
        let store = ProfileStore(defaults: UserDefaults(suiteName: "preview") ?? .standard)
        store.save(UserProfile(name: "なお", userID: "nao0701", location: "函館市", zodiac: "かに座", mbti: "ENFP", bio: "よろしくね！"))
        return store
    }
}
