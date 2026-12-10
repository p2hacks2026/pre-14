import SwiftUI

/// 初回起動で出す、アプリの使い方の説明（3枚）。Figma「オンボーディング案」の案A（OB-1〜3）。
/// 最後の「はじめる」か、1・2枚目の「スキップ」で終わり、はじめての設定（OnboardingView）へ進む。
struct IntroView: View {
    /// 説明を終えたとき（スキップ・はじめる）に呼ぶ。
    let onFinish: () -> Void
    @State private var page = 0

    private struct Page: Identifiable {
        enum Hero {
            case mark(Mark)
            case icon(AppIcon)
        }
        let id: Int
        let hero: Hero
        let ringColor: Color
        let title: String
        let message: String
    }

    private let pages: [Page] = [
        Page(id: 0, hero: .mark(.found), ringColor: .accent,
             title: "友達のいいところを見つけよう",
             message: "写真を撮って、相手のいいところを1つだけ書きます（12文字まで）。書いた言葉が、あなたの「！」になります。"),
        Page(id: 1, hero: .mark(.foundBy), ringColor: .glowCyan,
             title: "あなたのいいところも届くよ",
             message: "友達も同じ写真に、あなたのいいところを書いてくれます。もらった言葉が、あなたの「¡」になります。"),
        Page(id: 2, hero: .icon(.share), ringColor: .glassStroke,
             title: "まずは友達と交換しよう",
             message: "AirDropかリンクで、プロフィールを交換。そのあと、一緒にカメラで撮ってみよう。"),
    ]

    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        ZStack {
            AppBackground(glow: .onboarding)

            TabView(selection: $page) {
                ForEach(pages) { item in
                    pageView(item).tag(item.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .overlay(alignment: .topTrailing) {
            if !isLast {
                Button("スキップ", action: onFinish)
                    .textStyle(.bodyEmphasis)
                    .foregroundStyle(Color.textSub)
                    .frame(minHeight: 44)
                    .padding(.horizontal, Spacing.screen)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Spacing.s24) {
                progressDots
                AppButton(title: isLast ? "はじめる" : "次へ", style: .glass) {
                    if isLast {
                        onFinish()
                    } else {
                        withAnimation { page += 1 }
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.s8)
        }
    }

    private func pageView(_ item: Page) -> some View {
        VStack(spacing: Spacing.s24) {
            Spacer(minLength: Spacing.s40)
            hero(item)
            VStack(spacing: Spacing.gap) {
                Text(item.title)
                    .textStyle(.titleSmall)
                    .foregroundStyle(Color.textMain)
                Text(item.message)
                    .textStyle(.body)
                    .foregroundStyle(Color.textSub)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.s32)
            Spacer(minLength: Spacing.s40)
            Spacer(minLength: Spacing.s40)
        }
        .frame(maxWidth: .infinity)
    }

    /// 160ptのガラスの丸の中に、！・¡・共有アイコンを大きく出す。
    private func hero(_ item: Page) -> some View {
        ZStack {
            Circle()
                .fill(Color.clear)
                .glassSurface(in: Circle())
                .overlay(Circle().strokeBorder(item.ringColor, lineWidth: 1.5))
            Group {
                switch item.hero {
                case .mark(let mark):
                    Text(mark.symbol).textStyle(.titleLarge)
                case .icon(let icon):
                    Image(icon: icon).iconStyle(.large)
                }
            }
            .foregroundStyle(Color.textMain)
            .scaleEffect(2.6)   // 大きさのトークンがないので、拡大して合わせる（Figma: 約88pt）
        }
        .frame(width: 160, height: 160)
        .accessibilityHidden(true)
    }

    /// 進み具合を丸で出す。今のページだけ塗りつぶす。
    private var progressDots: some View {
        HStack(spacing: Spacing.s12) {
            ForEach(pages) { item in
                Circle()
                    .fill(item.id == page ? Color.textMain : Color.clear)
                    .overlay(Circle().strokeBorder(Color.textMain.opacity(item.id == page ? 1 : 0.5), lineWidth: 1.5))
                    .frame(width: 12, height: 12)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(page + 1)枚目、全\(pages.count)枚")
    }
}

#Preview {
    IntroView(onFinish: {})
}
