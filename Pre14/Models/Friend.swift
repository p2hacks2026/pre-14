import SwiftUI
import UIKit

/// Figmaのグラデーション（開始色→終了色）。写真が入るまでのダミー表示に使う。
struct GradientPair: Hashable {
    let from: UInt32
    let to: UInt32
}

func figmaGradient(_ pair: GradientPair) -> LinearGradient { figmaGradient(pair.from, pair.to) }

/// アルバムの1枚。
struct AlbumPhoto: Identifiable, Equatable {
    let id: String
    var colors: GradientPair
    /// 端末内の写真。nil のときは `colors` のグラデーションで表示する。
    var image: UIImage?
    var takenAt: Date
    var isFirstMeeting = false
    /// 「出会って1か月」などの節目ラベル。nil のものは上のグリッドに出す。
    var milestone: String?
    var friendComment: String?
    var myComment: String?

    static func == (lhs: AlbumPhoto, rhs: AlbumPhoto) -> Bool {
        lhs.id == rhs.id && lhs.myComment == rhs.myComment && lhs.friendComment == rhs.friendComment
    }
}

/// 友達（= 2人のアルバム1つ）。
struct Friend: Identifiable, Equatable {
    /// アルバムID（Firestoreの `albums/{pairKey}`）。サンプルは適当な文字列。
    let id: String
    var uid: String?
    var name: String
    var publicID: String
    var location = ""
    var zodiacSign = ""
    var mbti = ""
    var bio = ""
    var colors: GradientPair
    var metAt: Date
    var photos: [AlbumPhoto] = []
    var lastUpdatedAt: Date
    var reminderOn = true
    var reminderDays = 30
    /// ！ 見つけた数（自分が書いた、この友達のいいところ）。データができるまでは0（サンプルだけ値あり）。
    var found = 0
    /// ¡ 見つけられた数（この友達が書いてくれた、自分のいいところ）。
    var foundBy = 0
    /// この友達がもらった言葉（友達のプロフィールに丸で並べる）。データができるまでは空で、サンプルだけ値あり。
    var receivedWords: [String] = []

    var initial: String { String(name.prefix(1)) }

    var daysSinceMet: Int {
        max(0, Calendar.current.dateComponents([.day], from: metAt, to: Date()).day ?? 0)
    }

    var subtitle: String { "出会って\(daysSinceMet)日・写真\(photos.count)枚" }

    /// アルバム上部のグリッドに出す写真（先頭が大きいカード、続く4枚が小さいカード）。
    var heroPhoto: AlbumPhoto? { photos.first }
    var topTiles: [AlbumPhoto] { Array(photos.dropFirst().prefix(4)) }

    /// 足した写真を、どの節目にまとめるか（出会った日からの経過で決める）。
    /// 節目ラベルの本実装（Notion「2人のアルバム：節目ラベル」）ができたら、そちらに置き換える。
    func milestoneLabel(at date: Date) -> String {
        let days = max(0, Calendar.current.dateComponents([.day], from: metAt, to: date).day ?? 0)
        switch days {
        case ..<30: return "はじめの1か月"
        case ..<180: return "出会って1か月"
        case ..<365: return "出会って半年"
        default: return "出会って\(days / 365)年"
        }
    }

    /// 節目ごとのまとまり（上のグリッドに出した写真は含めない）。
    var milestoneSections: [MilestoneSection] {
        var sections: [MilestoneSection] = []
        for photo in photos.dropFirst(5) {
            guard let label = photo.milestone else { continue }
            if let index = sections.firstIndex(where: { $0.label == label }) {
                sections[index].photos.append(photo)
            } else {
                sections.append(MilestoneSection(label: label, date: photo.takenAt, photos: [photo]))
            }
        }
        return sections
    }
}

struct MilestoneSection: Identifiable {
    var id: String { label }
    let label: String
    let date: Date
    var photos: [AlbumPhoto]
}

extension Friend {
    /// 見た目確認用のサンプル。
    static var samples: [Friend] {
        let now = Date()
        func day(_ offset: Int) -> Date { Calendar.current.date(byAdding: .day, value: -offset, to: now) ?? now }

        func photos(_ count: Int, seed: Int, metDaysAgo: Int) -> [AlbumPhoto] {
            let palette: [GradientPair] = [
                GradientPair(from: 0x2E5A7A, to: 0xFF9B8E), GradientPair(from: 0x1F3B57, to: 0x5FA8D3),
                GradientPair(from: 0x7C5A8F, to: 0xFF6B5E), GradientPair(from: 0x4A7F8C, to: 0xF4EFE6),
                GradientPair(from: 0x2B4466, to: 0xC9A27A), GradientPair(from: 0x3B6E8F, to: 0xE9E4DA),
            ]
            return (0..<count).map { index in
                let milestone: String? = index < 5 ? nil : (index < 9 ? "出会って1か月" : "出会って42日")
                var photo = AlbumPhoto(
                    id: "sample-\(seed)-\(index)",
                    colors: palette[(index + seed) % palette.count],
                    takenAt: day(max(0, metDaysAgo - index * 3)),
                    isFirstMeeting: index == 0,
                    milestone: milestone
                )
                if index == 0 {
                    photo.friendComment = "はじめまして!! よろしくね"
                }
                return photo
            }
        }

        return [
            Friend(id: "sample-sayo", uid: nil, name: "さよ", publicID: "sayo0000", location: "札幌市", zodiacSign: "うお座", mbti: "INFP",
                   bio: "水族館に行きたい", colors: GradientPair(from: 0x2E5A7A, to: 0xFF9B8E), metAt: day(42),
                   photos: photos(12, seed: 0, metDaysAgo: 42), lastUpdatedAt: day(1), found: 5, foundBy: 7,
                   receivedWords: ["話しやすい", "聞き上手", "がんばりや", "笑顔がすてき", "オシャレ", "おもしろい", "やさしい"]),
            Friend(id: "sample-yui", uid: nil, name: "ゆい", publicID: "yui_1818", location: "函館市", zodiacSign: "しし座", mbti: "ENFJ",
                   bio: "カフェ巡りが好き", colors: GradientPair(from: 0x7C5A8F, to: 0xFF6B5E), metAt: day(18),
                   photos: photos(5, seed: 2, metDaysAgo: 18), lastUpdatedAt: day(3), found: 5, foundBy: 7,
                   receivedWords: ["やさしい", "おもしろい", "オシャレ", "聞き上手", "笑顔がすてき"]),
            Friend(id: "sample-taku", uid: nil, name: "たく", publicID: "taku.03", location: "", zodiacSign: "", mbti: "",
                   bio: "", colors: GradientPair(from: 0x1F3B57, to: 0x5FA8D3), metAt: day(3),
                   photos: photos(2, seed: 4, metDaysAgo: 3), lastUpdatedAt: day(3), found: 8, foundBy: 12,
                   receivedWords: ["話しやすい", "聞き上手", "がんばりや", "笑顔がすてき", "オシャレ", "おもしろい", "やさしい"]),
        ]
    }
}
