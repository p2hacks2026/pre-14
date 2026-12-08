import SwiftUI

/// 友達のプロフィール（Figma「08 友達のプロフィール」「09（リマインダーOFF）」）。
struct FriendProfileView: View {
    let friendID: String
    /// 友達を消したあと、ホームまで戻る。
    let onDeleted: () -> Void
    @EnvironmentObject private var friends: FriendsStore
    @State private var showDaysSheet = false
    @State private var showDeleteConfirm = false

    private static let dateFormat: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return formatter
    }()

    var body: some View {
        ZStack {
            ScreenBackground(glows: GlowPreset.my)

            if let friend = friends.friend(id: friendID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        header(friend)
                        bubbleCard(friend)
                        InfoCard(rows: [
                            ("最終更新", Self.dateFormat.string(from: friend.lastUpdatedAt)),
                            ("所在地", friend.location),
                            ("星座", friend.zodiacSign),
                            ("MBTI", friend.mbti),
                            ("一言", friend.bio),
                        ])
                        settings(friend)
                        deleteButton
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 64)
                    .padding(.bottom, 24)
                }
                .overlay(alignment: .top) {
                    HStack { BackButton(); Spacer() }
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showDaysSheet) {
            ReminderDaysSheet(current: friends.friend(id: friendID)?.reminderDays ?? 30) { days in
                friends.setReminderDays(days, friendID: friendID)
            }
            .presentationDetents([.height(480)])
            .appSheetStyle()
        }
        .alert("友達を削除しますか？", isPresented: $showDeleteConfirm) {
            Button("削除", role: .destructive) {
                friends.deleteFriend(id: friendID)
                onDeleted()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("\(friends.friend(id: friendID)?.name ?? "友達")とのアルバムを、この端末から消します。相手の端末とサーバーには残ります。")
        }
    }

    /// この友達のいいところ（あなたが見つけたもの）。
    private func bubbleCard(_ friend: Friend) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(friend.name)のいいところ")
                Spacer()
                Text("\(friend.foundPhotos.count)こ見つけました")
            }
            .font(.system(size: 11))
            .foregroundStyle(Color.appTextSub)
            .padding(.horizontal, 4)

            Group {
                if friend.foundPhotos.isEmpty {
                    Text("まだ見つけていません。ホームの＋から、いいところを撮ろう")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.appTextSub)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    BubbleCloud(bubbles: Bubble.make(from: friend.foundPhotos) { _ in "あなた" })
                }
            }
            .padding(10)
            .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
        }
    }

    private func header(_ friend: Friend) -> some View {
        HStack(spacing: 16) {
            AvatarView(initial: friend.initial, colors: (friend.colors.from, 0xE9E4DA), size: 80)
            VStack(alignment: .leading, spacing: 2) {
                Text(friend.name)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text("@\(friend.publicID)")
                    .font(.system(size: 15))
                    .foregroundStyle(Color.appTextSub)
            }
        }
    }

    private func settings(_ friend: Friend) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("設定")
                .font(.system(size: 13))
                .foregroundStyle(Color.appTextSub)
                .padding(.top, 6)

            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("リマインダー")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.appText)
                        Text("最終更新から設定日数が過ぎたら通知")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.appTextSub)
                    }
                    Spacer()
                    // TODO: 通知の実装は別タスク。いまは設定を端末内に覚えるだけ
                    Toggle("", isOn: Binding(
                        get: { friend.reminderOn },
                        set: { friends.setReminder(on: $0, friendID: friendID) }
                    ))
                    .labelsHidden()
                    .tint(Color.appAccent)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

                Rectangle().fill(Color.appGlassStroke).frame(height: 1).padding(.horizontal, 18)

                Button { showDaysSheet = true } label: {
                    HStack {
                        Text("通知までの日数")
                            .foregroundStyle(Color.appTextSub)
                        Spacer()
                        Text("\(friend.reminderDays)日")
                            .fontWeight(.medium)
                            .foregroundStyle(Color.appText)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.appTextSub)
                    }
                    .font(.system(size: 15))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!friend.reminderOn)
                .opacity(friend.reminderOn ? 1 : 0.4)
            }
            .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
        }
    }

    private var deleteButton: some View {
        Button { showDeleteConfirm = true } label: {
            Text("友達を削除")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.appDanger)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .glassBackground(Capsule())
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }
}

/// 通知までの日数を選ぶシート（Figma「24 通知までの日数」）。
struct ReminderDaysSheet: View {
    let onDone: (Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int

    private static let options = [7, 14, 30, 60, 90]

    init(current: Int, onDone: @escaping (Int) -> Void) {
        _selected = State(initialValue: current)
        self.onDone = onDone
    }

    var body: some View {
        VStack(spacing: 10) {
            Text("通知までの日数")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.appText)
                .padding(.top, 20)
            Text("最終更新から、この日数が過ぎたら通知します")
                .font(.system(size: 12))
                .foregroundStyle(Color.appTextSub)

            VStack(spacing: 0) {
                ForEach(Self.options, id: \.self) { days in
                    Button { selected = days } label: {
                        HStack(spacing: 12) {
                            RadioMark(isOn: selected == days)
                            Text("\(days)日")
                                .font(.system(size: 15, weight: selected == days ? .semibold : .regular))
                                .foregroundStyle(Color.appText)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .glassBackground(RoundedRectangle(cornerRadius: 16))

            PrimaryButton(title: "完了") {
                onDone(selected)
                dismiss()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
    }
}
