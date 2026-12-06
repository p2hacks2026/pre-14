import SwiftUI

/// 共通コンポーネントの見本。Xcode のプレビューで確認するためのもので、アプリの画面には出さない。
struct ComponentsPreview: View {
    @State private var name = ""
    @State private var filled = "さよ"

    var body: some View {
        ZStack {
            Color.base.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.s24) {
                    section("AppButton") {
                        HStack(spacing: Spacing.gap) {
                            AppButton(title: "はじめる") {}
                            AppButton(title: "あとで", style: .glass) {}
                        }
                        HStack(spacing: Spacing.gap) {
                            AppButton(title: "無効") {}.disabled(true)
                            AppButton(title: "無効", style: .glass) {}.disabled(true)
                        }
                    }
                    section("AddButton") {
                        HStack(spacing: Spacing.gap) {
                            AddButton {}
                            AddButton {}.disabled(true)
                        }
                    }
                    section("InputField") {
                        InputField(label: "名前", placeholder: "名前を入れてね", text: $name)
                        InputField(label: "名前（入力済み）", text: $filled)
                        InputField(label: "名前（無効）", text: $filled).disabled(true)
                    }
                    section("CommentBubble") {
                        CommentBubble(text: "また会おうね！", side: .friend)
                        CommentBubble(text: "うん、来月ぜひ", side: .mine)
                    }
                    section("Avatar / Photo") {
                        HStack(spacing: Spacing.gap) {
                            Avatar(initial: "さ")
                            Avatar(initial: "な", isMine: true)
                            PhotoThumbnail()
                        }
                    }
                    section("FriendCard") {
                        FriendCard(name: "さよ", caption: "出会って42日・写真12枚", onAdd: {})
                    }
                    section("MilestoneLabel") {
                        MilestoneLabel(label: "出会って1か月", date: "11/24")
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.s24)
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Spacing.gap) {
            Text(title).textStyle(.label).foregroundStyle(Color.textSub)
            content()
        }
    }
}

#Preview("Dark") { ComponentsPreview().preferredColorScheme(.dark) }
#Preview("Light") { ComponentsPreview().preferredColorScheme(.light) }
