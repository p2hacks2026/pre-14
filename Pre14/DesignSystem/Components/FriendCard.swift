import SwiftUI

/// ホームの友達カード 高さ108（Figma: Friend card、Prototype v2）。白のガラスのカード。
/// 左に2人の写真、その右にアイコン・名前・@ID（下揃え）、下に「！ ¡」の数。
/// タップで友達との写真へ進むので、`NavigationLink` や `Button` で包んで使う。
///
/// ```swift
/// NavigationLink { FriendPhotosView(friend: friend) } label: {
///     FriendCard(name: "たく", userID: "Taky68", found: 8, foundBy: 12)
/// }
/// .buttonStyle(.plain)
/// ```
struct FriendCard: View {
    let name: String
    /// @ のうしろの ID
    let userID: String
    /// ！ 見つけた数
    let found: Int
    /// ¡ 見つけられた数
    let foundBy: Int
    /// 2人の写真（いちばん新しいものなど）。nil ならダミー
    var photo: Image? = nil
    var avatar: Image? = nil

    var body: some View {
        HStack(spacing: Spacing.s12) {
            PhotoThumbnail(image: photo, size: 88, cornerRadius: Radius.md)
            VStack(alignment: .leading, spacing: Spacing.s8) {
                HStack(spacing: Spacing.s4) {
                    Avatar(initial: String(name.prefix(1)), image: avatar, size: 34)
                    NameAndID(name: name, userID: userID, nameStyle: .titleSmall)
                }
                MarkCounts(found: found, foundBy: foundBy)
                    .padding(.leading, Spacing.s4)
            }
            .foregroundStyle(Color.textMain)
            Spacer(minLength: 0)
        }
        .padding(Spacing.s8)
        .frame(maxWidth: .infinity, minHeight: 108)
        .glassCard()
    }
}

/// ホームの自分のカード 高さ112（Figma: My card）。白のガラスのカード。タップで My へ。
///
/// ```swift
/// NavigationLink { MyView() } label: {
///     MyCard(name: "なお", userID: "nao0701", found: 24, foundBy: 18)
/// }
/// .buttonStyle(.plain)
/// ```
struct MyCard: View {
    let name: String
    let userID: String
    let found: Int
    let foundBy: Int
    var avatar: Image? = nil

    var body: some View {
        HStack(spacing: Spacing.s16) {
            Avatar(initial: String(name.prefix(1)), image: avatar, size: 64)
            VStack(alignment: .leading, spacing: Spacing.s8) {
                NameAndID(name: name, userID: userID, nameStyle: .titleSmall)
                MarkCounts(found: found, foundBy: foundBy)
            }
            .foregroundStyle(Color.textMain)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.s20)
        .frame(maxWidth: .infinity, minHeight: 112)
        .glassCard()
    }
}

/// 名前と @ID を下揃えで並べる（Figma: ホームのカード・友達との写真のヘッダー）。
struct NameAndID: View {
    let name: String
    let userID: String
    var nameStyle: AppTextStyle = .headline

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: Spacing.s8) {
            Text(name)
                .textStyle(nameStyle)
                .foregroundStyle(Color.textMain)
            Text("@\(userID)")
                .textStyle(.callout)
                .foregroundStyle(Color.textSub)
        }
        .lineLimit(1)
    }
}
