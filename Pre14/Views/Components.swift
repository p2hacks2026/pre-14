import SwiftUI
import UIKit

// MARK: - ガラス風の見た目

extension View {
    /// Figmaの「backdrop-blur 10 + color/glass + color/glass-stroke の1pt枠」。
    func glassBackground<S: InsettableShape>(_ shape: S, lineWidth: CGFloat = 1) -> some View {
        background(shape.fill(.ultraThinMaterial).overlay(shape.fill(Color.appGlass)))
            .overlay(shape.strokeBorder(Color.appGlassStroke, lineWidth: lineWidth))
    }
}

/// 丸いガラスのアイコンボタン（Figma: Button - Liquid Glass - Symbol）。
struct GlassCircleButton: View {
    let systemName: String
    var size: CGFloat = 44
    var tint: Color = .appText
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size * 0.45, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .glassBackground(Circle())
        }
        .buttonStyle(.plain)
    }
}

/// 角丸ピルのガラスボタン（Figma: Button - Liquid Glass - Text）。
struct GlassPillButton: View {
    let title: String
    var height: CGFloat = 50
    var fontSize: CGFloat = 17
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundStyle(Color.appText)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .glassBackground(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - アバター

struct AvatarView: View {
    let initial: String
    let colors: (UInt32, UInt32)
    let size: CGFloat
    /// アイコン写真。nil のときは、イニシャルとグラデーション。
    var image: UIImage? = nil

    var body: some View {
        Circle()
            .fill(figmaGradient(colors.0, colors.1))
            .frame(width: size, height: size)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size, height: size)
                        .clipShape(Circle())
                } else {
                    Text(initial)
                        .font(.system(size: size * 0.4, weight: .bold))
                        .foregroundStyle(Color.appBase)
                }
            }
            .overlay(Circle().strokeBorder(Color.appGlassStroke, lineWidth: 1.5))
    }
}

// MARK: - 背景の光

struct GlowSpec {
    let color: Color
    let size: CGFloat
    /// 402×874 のデザイン上の左上座標。
    let x: CGFloat
    let y: CGFloat
}

/// Figma画面ごとの Glow ×3 の配置。Figmaの inset(-25% など)を含めた見た目のサイズ・位置にしてある。
enum GlowPreset {
    static let home: [GlowSpec] = [
        GlowSpec(color: .appGlowCyan, size: 480, x: -200, y: 180),
        GlowSpec(color: .appGlowCoral, size: 460, x: 120, y: 480),
        GlowSpec(color: .appGlowMilk, size: 420, x: 10, y: -170),
    ]
    static let onboarding: [GlowSpec] = [
        GlowSpec(color: .appGlowCyan, size: 480, x: -180, y: 20),
        GlowSpec(color: .appGlowCoral, size: 480, x: 120, y: 480),
        GlowSpec(color: .appGlowMilk, size: 400, x: 70, y: -180),
    ]
    static let my: [GlowSpec] = [
        GlowSpec(color: .appGlowCyan, size: 460, x: 140, y: -160),
        GlowSpec(color: .appGlowCoral, size: 480, x: -220, y: 440),
        GlowSpec(color: .appGlowMilk, size: 400, x: 100, y: 620),
    ]
}

/// FigmaのGlowはSVG素材だが取得できなかったため、色の変数を使ったRadialGradientで近似している。
struct GlowBackground: View {
    let glows: [GlowSpec]

    var body: some View {
        // 光の円は画面より大きい（480pt など）。大きさが親のレイアウトに影響すると、画面が横に広がって
        // 左右の余白（20pt）が欠けるので、`Color.clear` の上に重ねる（重ねたものは、親の大きさを変えない）。
        Color.clear
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    ForEach(glows.indices, id: \.self) { index in
                        let glow = glows[index]
                        Circle()
                            .fill(RadialGradient(colors: [glow.color, glow.color.opacity(0)], center: .center, startRadius: 0, endRadius: glow.size / 2))
                            .frame(width: glow.size, height: glow.size)
                            .offset(x: glow.x, y: glow.y)
                    }
                }
            }
            .clipped()
            .allowsHitTesting(false)
            .ignoresSafeArea()
    }
}

/// 全画面共通の背景（ベース色 + 光）。
struct ScreenBackground: View {
    let glows: [GlowSpec]

    var body: some View {
        ZStack {
            Color.appBase.ignoresSafeArea()
            GlowBackground(glows: glows)
        }
    }
}

// MARK: - ボタン・部品（画面をまたいで使うもの）

/// コーラルの大きいボタン（Figma: AppButton Primary）。1画面に1つまで。
struct PrimaryButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.appOnAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Color.appAccent, in: Capsule())
        }
        .buttonStyle(PressableStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

/// 押している間だけ、少し暗いコーラルにするためのスタイル。
private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// 左上の「戻る」ボタン。
struct BackButton: View {
    @Environment(\.dismiss) private var dismiss
    var systemName = "chevron.left"

    var body: some View {
        GlassCircleButton(systemName: systemName) { dismiss() }
    }
}

/// 写真の上に出す小さなラベル（「はじめまして」など）。
struct PhotoChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color.appText)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.appGlassStroke, lineWidth: 1))
    }
}

/// 項目名と値が並ぶカード（プロフィールの情報）。値が空なら「未設定」。
struct InfoCard: View {
    let rows: [(String, String)]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                if index > 0 {
                    Rectangle().fill(Color.appGlassStroke).frame(height: 1).padding(.horizontal, 18)
                }
                HStack {
                    Text(rows[index].0)
                        .foregroundStyle(Color.appTextSub)
                    Spacer(minLength: 16)
                    Text(rows[index].1.isEmpty ? "未設定" : rows[index].1)
                        .fontWeight(.medium)
                        .foregroundStyle(rows[index].1.isEmpty ? Color.appTextSub.opacity(0.7) : Color.appText)
                        .multilineTextAlignment(.trailing)
                }
                .font(.system(size: 15))
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
            }
        }
        .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// 写真1枚の表示。端末内の写真があればそれを、なければダミーのグラデーションを、枠いっぱいに出す。
struct PhotoFill: View {
    let photo: AlbumPhoto

    var body: some View {
        if let image = photo.image {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            figmaGradient(photo.colors)
        }
    }
}

/// 正方形の写真サムネイル（幅いっぱい）。
struct PhotoThumb: View {
    let photo: AlbumPhoto
    var cornerRadius: CGFloat = 16

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay(PhotoFill(photo: photo))
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
    }
}

// MARK: - 共有シート（AirDropなど）

/// iOS標準の共有シート。AirDropは、ここから選んで送る。
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct ShareItem: Identifiable {
    let id = UUID()
    let items: [Any]
}

/// 招待リンクを共有シートに渡す。送り先によって中身を変える。
/// - AirDrop: リンクだけ（実機で、相手のアプリが開くことを確認済みの形）
/// - メッセージ・LINE・コピーなど: 誘い文とリンク。`pre14://` は押せない場合があるので、
///   アプリを入れてからリンクをコピーして開けるよう、文章で伝える。
final class InviteShareSource: NSObject, UIActivityItemSource {
    let url: URL

    init(url: URL) { self.url = url }

    static func message(for url: URL) -> String {
        "OverTureで友達になろう！アプリを入れたら、このリンクを開いてね（押せないときは、リンクをコピーしてSafariのアドレス欄に貼ってね）\n\(url.absoluteString)"
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        url
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        activityType == .airDrop ? url : Self.message(for: url)
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
        "OverTureへの招待"
    }
}

// MARK: - 下から出るシートの見た目（Figma: 通知までの日数 など）

extension View {
    func appSheetStyle() -> some View {
        self
            .presentationBackground(Color(hex: 0x1B2A47))
            .presentationCornerRadius(28)
            .presentationDragIndicator(.visible)
    }
}

/// ナビゲーションバーを隠したままでも、左端からのスワイプで戻れるようにする。
extension UINavigationController: UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}

// MARK: - いいところのバブル（プロフィール／My）

/// バブル1つ。`word` がいいところ、`name` が見つけた人（または見つけられた人）。
struct Bubble: Identifiable {
    let word: String
    let name: String
    var id: String { word }

    /// ひと言ごとにまとめ、多い順に並べる（同数は、先に出てきた順）。
    static func make(from photos: [AlbumPhoto], nameFor: (AlbumPhoto) -> String) -> [Bubble] {
        var order: [String] = []
        var counts: [String: Int] = [:]
        var names: [String: String] = [:]
        for photo in photos {
            guard let word = photo.caption, !word.isEmpty else { continue }
            if counts[word] == nil { order.append(word); names[word] = nameFor(photo) }
            counts[word, default: 0] += 1
        }
        return order.enumerated()
            .sorted { (counts[$0.element] ?? 0, -$0.offset) > (counts[$1.element] ?? 0, -$1.offset) }
            .map { Bubble(word: $0.element, name: names[$0.element] ?? "") }
    }
}

/// 丸いバブルを散らして並べる。決まった位置に、大きいものから順に置く（Figma「03 My」「08 友達のプロフィール」）。
struct BubbleCloud: View {
    let bubbles: [Bubble]
    /// 真ん中に置くもの（Myでは自分のアイコン）。nil なら、真ん中にもバブルを置く。
    var center: AnyView?

    /// (x, y, 直径)。320×290の中での位置。
    private static let slots: [(CGFloat, CGFloat, CGFloat)] = [
        (80, 110, 124), (240, 68, 104), (322, 140, 66), (290, 225, 104),
        (172, 235, 84), (72, 230, 86), (125, 28, 56), (180, 150, 80),
    ]
    private static let canvas = CGSize(width: 360, height: 290)

    var body: some View {
        let slots = center == nil ? Self.slots : Array(Self.slots.prefix(7))
        GeometryReader { geometry in
            let scale = min(1, geometry.size.width / Self.canvas.width)
            ZStack(alignment: .topLeading) {
                ForEach(Array(bubbles.prefix(slots.count).enumerated()), id: \.element.id) { index, bubble in
                    let slot = slots[index]
                    bubbleView(bubble, diameter: slot.2)
                        .scaleEffect(scale)
                        .position(x: slot.0 * scale, y: slot.1 * scale)
                }
                if let center {
                    center.scaleEffect(scale).position(x: 180 * scale, y: 150 * scale)
                }
            }
        }
        .frame(height: Self.canvas.height)
    }

    private func bubbleView(_ bubble: Bubble, diameter: CGFloat) -> some View {
        VStack(spacing: 1) {
            Text(bubble.word)
                .font(.system(size: max(12, diameter * 0.17), weight: .semibold))
                .foregroundStyle(Color.appText)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
            Text(bubble.name)
                .font(.system(size: 9))
                .foregroundStyle(Color.appTextSub)
        }
        .padding(8)
        .frame(width: diameter, height: diameter)
        .background(Color.appDeep.opacity(0.7), in: Circle())
        .overlay(Circle().strokeBorder(Color.appGlassStroke, lineWidth: 1))
    }
}
