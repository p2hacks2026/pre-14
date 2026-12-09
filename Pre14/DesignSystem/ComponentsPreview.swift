import SwiftUI

/// 共通コンポーネントの見本。Xcode のプレビューで確認するためのもので、アプリの画面には出さない。
///
/// 画面を組むときは、ここにある部品とトークン（AppColors・AppTypography・AppLayout）だけを使う。
/// `Views/Components.swift`・`Views/Theme.swift` の古い部品（ダーク固定）は、次のものに置き換える。
///
/// | 古い部品                         | 新しい部品                              |
/// |----------------------------------|-----------------------------------------|
/// | `PrimaryButton`                  | `AppButton(title:)`                     |
/// | `GlassPillButton`                | `AppButton(title:style: .glass)`        |
/// | `GlassCircleButton`              | `IconButton(systemName:label:)`         |
/// | `BackButton`                     | `DismissButton()`                       |
/// | `AvatarView`                     | `Avatar(initial:image:size:)`           |
/// | `PhotoThumb`                     | `PhotoThumbnail(image:size:)`           |
/// | `PhotoChip`                      | `PhotoTag(text:)`                       |
/// | `InfoCard`                       | `InfoListCard(rows:)`                   |
/// | `ScreenBackground(glows:)`       | `AppBackground(glow:)`                  |
/// | `.glassBackground(_:)`           | `.glassSurface(in:)`                    |
/// | `.appSheetStyle()`               | `.appSheet()`                           |
/// | `Color.appText` など             | `Color.textMain` など（AppColors.swift）|
///
/// Ver2（！と¡・ガラスのカード版）で足した部品：
/// `.glassCard()`・`MyCard`・`FriendCard`・`NameAndID`・`Mark`／`MarkCounts`／`MarkHeading`・
/// `WordBubble`／`WordCluster`・`WordChip`・`AppButton(style: .outline)`・`SmallOutlineButton`・
/// `InputField(maxLength:)`
struct ComponentsPreview: View {
    @State private var name = ""
    @State private var filled = "さよ"
    @State private var showSheet = false
    @State private var word = "やさしい"

    var body: some View {
        ZStack {
            AppBackground(glow: .home)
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
                        HStack(spacing: Spacing.gap) {
                            AppButton(title: "カメラで撮る", style: .outline) {}
                            AppButton(title: "無効", style: .outline) {}.disabled(true)
                        }
                    }
                    section("SmallOutlineButton") {
                        HStack(spacing: Spacing.gap) {
                            SmallOutlineButton(title: "プロフィール") {}
                            SmallOutlineButton(title: "一覧") {}
                        }
                    }
                    section("IconButton / DismissButton") {
                        HStack(spacing: Spacing.gap) {
                            DismissButton()
                            DismissButton(systemName: "xmark")
                            IconButton(systemName: "square.and.arrow.up", label: "共有") {}
                            IconButton(systemName: "trash", label: "削除") {}.disabled(true)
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
                        InputField(label: "", placeholder: "相手のいいところ", text: $word, maxLength: 12)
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
                    section("PhotoTag") {
                        PhotoThumbnail(size: 160)
                            .overlay(alignment: .topLeading) {
                                PhotoTag(text: "はじめまして").padding(Spacing.s8)
                            }
                    }
                    section("InfoListCard") {
                        InfoListCard(rows: [
                            .init(title: "ID", value: "sayo_0518"),
                            .init(title: "住んでいるところ", value: "函館"),
                            .init(title: "MBTI", value: ""),
                        ])
                    }
                    section("MyCard / FriendCard（Ver2 のガラスのカード）") {
                        MyCard(name: "なお", userID: "nao0701", found: 24, foundBy: 18)
                        FriendCard(name: "たく", userID: "Taky68", found: 8, foundBy: 12)
                    }
                    section("Mark（！と¡）") {
                        MarkCounts(found: 8, foundBy: 12).foregroundStyle(Color.textMain)
                        HStack {
                            VStack(alignment: .leading, spacing: Spacing.s4) {
                                MarkHeading(mark: .found, count: 24)
                                MarkHeading(mark: .foundBy, count: 18)
                            }
                            Spacer()
                            SmallOutlineButton(title: "一覧") {}
                        }
                    }
                    section("WordBubble / WordCluster") {
                        HStack(spacing: Spacing.s8) {
                            WordBubble(word: "聞き上手")
                            WordBubble(word: "笑顔がすてき")
                            WordBubble(word: "やさしい", friendName: "さよ")
                        }
                        WordCluster(words: ["話しやすい", "聞き上手", "がんばりや", "笑顔がすてき", "オシャレ", "おもしろい", "やさしい"])
                    }
                    section("WordChip") {
                        VStack(alignment: .leading, spacing: Spacing.s8) {
                            Text("\(Mark.found.symbol) さよ のいいところ").textStyle(.caption).foregroundStyle(Color.textSub)
                            WordChip(text: "やさしい")
                        }
                        PhotoThumbnail(size: 160)
                            .overlay(alignment: .bottomLeading) {
                                WordChip(text: "やさしい", mark: .foundBy, size: .small).padding(Spacing.s8)
                            }
                    }
                    section("MilestoneLabel") {
                        MilestoneLabel(label: "出会って1か月", date: "11/24")
                    }
                    section("appSheet") {
                        AppButton(title: "シートを開く", style: .glass) { showSheet = true }
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.s24)
            }
        }
        .sheet(isPresented: $showSheet) {
            VStack(spacing: Spacing.s16) {
                Text("シートの見本").textStyle(.titleMedium).foregroundStyle(Color.textMain)
                AppButton(title: "閉じる", style: .glass) { showSheet = false }
            }
            .padding(Spacing.screen)
            .presentationDetents([.height(220)])
            .appSheet()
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
