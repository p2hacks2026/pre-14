import PhotosUI
import SwiftUI

/// 友達追加の流れ（Figma 11 → 12 → 13）。招待を受けたあとに、全画面で出す。
/// はじめましてカメラ → 写真の確認 → あいさつを選ぶ → 送る。
struct MeetingFlowView: View {
    let friendID: String
    @EnvironmentObject private var friends: FriendsStore
    @EnvironmentObject private var profileStore: ProfileStore
    @EnvironmentObject private var invites: InviteCoordinator
    @Environment(\.dismiss) private var dismiss

    private enum Step {
        case camera
        case confirm(UIImage)
        case greeting(UIImage)
    }

    @State private var step = Step.camera

    private var friendName: String { friends.friend(id: friendID)?.name ?? "友達" }

    var body: some View {
        switch step {
        case .camera:
            MeetCameraView(
                showsFrame: true,
                onCaptured: { step = .confirm($0) },
                onClose: { dismiss() }
            )
        case .confirm(let image):
            PhotoConfirmView(
                image: image,
                showsFrame: true,
                onRetake: { step = .camera },
                onDone: { step = .greeting($0) }
            )
        case .greeting(let image):
            GreetingView(image: image, friendName: friendName) { greeting in
                friends.sendFirstPhoto(image, greeting: greeting, to: friendID, myUID: profileStore.uid)
                invites.openFriendID = friendID
                dismiss()
            }
        }
    }
}

// MARK: - 11 はじめましてカメラ

struct MeetCameraView: View {
    /// 上に出す案内。友達追加では「はじめまして」、写真を足すときやアイコンでは別の文にする。
    var caption = "2人で写って、はじめましての1枚を撮ろう"
    /// true なら、撮影枠に「はじめまして」の枠（CameraFrame）を重ねる。写真への焼き込みは、確認画面で「完了」を押したときに行う。
    var showsFrame = false
    /// false なら「ライブラリ」ボタンを出さない（v2: 写真はアプリのカメラで撮ったものだけ）。
    var allowsLibrary = true
    let onCaptured: (UIImage) -> Void
    let onClose: () -> Void
    @StateObject private var camera = CameraModel()
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        ZStack {
            Color.appDeep.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                viewfinder
                Spacer(minLength: 0)
                controls
            }
        }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: camera.capturedImage) { _, image in
            if let image { onCaptured(image) }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    onCaptured(image.centerSquare())
                }
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack {
                GlassCircleButton(systemName: "xmark", action: onClose)
                Spacer()
            }
            Text(caption)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.appText)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
            if let message = camera.message {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.appTextSub)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    /// 1:1の撮影枠。実機ではカメラ映像、シミュレーターではダミーのグラデーション。
    private var viewfinder: some View {
        ZStack {
            if camera.isSimulator {
                LinearGradient(colors: [Color(hex: 0x2E5A7A), Color(hex: 0x5FA8D3), Color(hex: 0xFF9B8E)], startPoint: .top, endPoint: .bottom)
            } else {
                CameraPreview(session: camera.session)
            }
        }
        .overlay { if showsFrame { CameraFrameOverlay() } }
        .aspectRatio(1, contentMode: .fit)
        .clipped()
    }

    private var controls: some View {
        HStack {
            if allowsLibrary {
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Text("ライブラリ")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.appText)
                        .padding(.horizontal, 16)
                        .frame(height: 34)
                        .glassBackground(Capsule())
                }
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
            Spacer()
            Button { camera.capture() } label: {
                Circle()
                    .fill(Color.appText)
                    .frame(width: 62, height: 62)
                    .padding(4)
                    .overlay(Circle().strokeBorder(Color.appText, lineWidth: 3))
            }
            .buttonStyle(.plain)
            Spacer()
            IconButton(systemName: "camera.rotate", label: "カメラを反転") { camera.flip() }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .background(Color.appBase.ignoresSafeArea(edges: .bottom))
    }
}

// MARK: - 12 写真の確認（回転）

struct PhotoConfirmView: View {
    let showsFrame: Bool
    /// true なら「完了」で枠を写真に焼き込む。false なら元の写真を渡す（ホームから撮るときは、相手が決まってから焼き込む）。
    let bakesFrame: Bool
    let onRetake: () -> Void
    let onDone: (UIImage) -> Void
    /// 渡すと、相手のいいところ（12文字まで）を入力する欄を出す（Figma 17・17c）。入力するまで「完了」は押せない。
    let onDoneWithWord: ((UIImage, String) -> Void)?
    @State private var image: UIImage
    @State private var word = ""

    static let wordLimit = 12

    private var trimmedWord: String { word.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// showsFrame が true のときは、枠を重ねて見せる。回転しても枠は回らず、「完了」で写真に焼き込む。
    init(
        image: UIImage,
        showsFrame: Bool = false,
        bakesFrame: Bool = true,
        onRetake: @escaping () -> Void,
        onDone: @escaping (UIImage) -> Void = { _ in },
        onDoneWithWord: ((UIImage, String) -> Void)? = nil
    ) {
        _image = State(initialValue: image)
        self.showsFrame = showsFrame
        self.bakesFrame = bakesFrame
        self.onRetake = onRetake
        self.onDone = onDone
        self.onDoneWithWord = onDoneWithWord
    }

    var body: some View {
        ZStack {
            Color.appBase.ignoresSafeArea()

            VStack(spacing: 0) {
                ZStack {
                    Text("写真の確認")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.appText)
                    HStack {
                        Spacer()
                        Button { image = image.rotatedClockwise() } label: {
                            Text("回転")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color.appText)
                                .padding(.horizontal, 12)
                                .frame(height: 30)
                                .glassBackground(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                Spacer(minLength: 0)
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .overlay { if showsFrame { CameraFrameOverlay() } }
                    .overlay(alignment: .bottomLeading) {
                        if onDoneWithWord != nil, !trimmedWord.isEmpty {
                            WordChip(text: trimmedWord, mark: .found, size: .small)
                                .padding(Spacing.s12)
                        }
                    }
                if onDoneWithWord != nil {
                    VStack(spacing: Spacing.s8) {
                        InputField(label: "", placeholder: "例：やさしい", text: $word, maxLength: Self.wordLimit)
                        Text("相手のいいところを1つ書こう（\(Self.wordLimit)文字まで）")
                            .textStyle(.caption)
                            .foregroundStyle(Color.textMain)
                    }
                    .padding(.horizontal, Spacing.screen)
                    .padding(.top, Spacing.s16)
                } else {
                    Text("向きがちがうときは「回転」で直せます")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.appText)
                        .padding(.top, 12)
                }
                Spacer(minLength: 0)

                HStack(spacing: 12) {
                    GlassPillButton(title: "やり直す", action: onRetake)
                    PrimaryButton(title: "完了", isEnabled: onDoneWithWord == nil || !trimmedWord.isEmpty) {
                        let finished = showsFrame && bakesFrame ? image.withCameraFrame() : image
                        if let onDoneWithWord { onDoneWithWord(finished, trimmedWord) } else { onDone(finished) }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
    }
}

// MARK: - 13 あいさつを選ぶ

struct GreetingView: View {
    let image: UIImage
    let friendName: String
    let onSend: (String) -> Void

    static let greetings = ["はじめまして!! よろしくね", "こちらこそ!! よろしく!"]
    @State private var selected = 0

    var body: some View {
        ZStack {
            ScreenBackground(glows: GlowPreset.onboarding)

            VStack(spacing: 12) {
                Text("はじめましての1枚が撮れました！")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.appText)
                    .padding(.top, 24)
                Text("ひと言そえて、はじめましてを\(friendName)に送ろう")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.appTextSub)
                    .multilineTextAlignment(.center)

                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 300, height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.card))
                    .padding(.vertical, 8)

                VStack(spacing: 0) {
                    ForEach(Self.greetings.indices, id: \.self) { index in
                        if index > 0 {
                            Rectangle().fill(Color.appGlassStroke).frame(height: 1).padding(.horizontal, 16)
                        }
                        Button { selected = index } label: {
                            HStack(spacing: 12) {
                                RadioMark(isOn: selected == index)
                                Text(Self.greetings[index])
                                    .font(.system(size: 15, weight: selected == index ? .semibold : .regular))
                                    .foregroundStyle(Color.appText)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
                .padding(.horizontal, 20)

                Spacer(minLength: 0)
            }
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: "送る") { onSend(Self.greetings[selected]) }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
        }
    }
}

/// ラジオボタン（選ぶとコーラルで塗る）。
struct RadioMark: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(isOn ? Color.appAccent : Color.appTextSub, lineWidth: 1.5)
            if isOn { Circle().fill(Color.appAccent).padding(2) }
        }
        .frame(width: 24, height: 24)
    }
}

// MARK: - 16〜17b 撮ってから、いいところを書く流れ

/// カメラ（16・16b）→ 写真の確認でいいところを入力（17・17c）→（友達が決まっていなければ）誰と撮った？（17b）。
/// - `friendID` を渡す（友達のページの＋）：その友達に決まっているので、「誰と撮った？」は出さない。
///   その友達の写真がまだないときだけ、「はじめまして」の枠を重ねて焼き込む。
/// - 渡さない（ホームの「カメラで撮る」）：写真の確認のあとで友達を選ぶ。写真がまだない友達が1人でもいれば枠を見せ、
///   選んだ友達に写真がないときだけ焼き込む。
/// 写真の入手はアプリのカメラだけ（ライブラリなし）。選び終えたら `onFinished` に渡して閉じる。
struct PhotoWordFlow: View {
    var friendID: String? = nil
    var caption = "友達と一緒に写真を撮ろう"
    let onFinished: (String, UIImage, String) -> Void
    @EnvironmentObject private var friends: FriendsStore
    @Environment(\.dismiss) private var dismiss

    private enum Step {
        case camera
        case confirm(UIImage)
        case pick(UIImage, String)
    }

    @State private var step = Step.camera

    /// 枠を重ねて見せるか。
    private var showsFrame: Bool {
        if let friendID { return friends.friend(id: friendID)?.photos.isEmpty ?? false }
        return friends.friends.contains { $0.photos.isEmpty }
    }

    var body: some View {
        switch step {
        case .camera:
            MeetCameraView(
                caption: caption,
                showsFrame: showsFrame,
                allowsLibrary: false,
                onCaptured: { step = .confirm($0) },
                onClose: { dismiss() }
            )
        case .confirm(let image):
            PhotoConfirmView(
                image: image,
                showsFrame: showsFrame,
                // 友達が決まっているときは、ここで焼き込む。ホームからは、相手が決まってから焼き込む。
                bakesFrame: friendID != nil,
                onRetake: { step = .camera },
                onDoneWithWord: { finished, word in
                    if let friendID {
                        onFinished(friendID, finished, word)
                        dismiss()
                    } else {
                        step = .pick(finished, word)
                    }
                }
            )
        case .pick(let image, let word):
            FriendPickerView(
                onBack: { step = .confirm(image) },
                onPick: { id in
                    // 選んだ友達に写真がまだないときだけ、枠を焼き込む
                    let isFirst = friends.friend(id: id)?.photos.isEmpty ?? false
                    onFinished(id, showsFrame && isFirst ? image.withCameraFrame() : image, word)
                    dismiss()
                }
            )
        }
    }
}

/// 17b 誰と撮った？。友達を1人選ぶ。
private struct FriendPickerView: View {
    let onBack: () -> Void
    let onPick: (String) -> Void
    @EnvironmentObject private var friends: FriendsStore

    var body: some View {
        ZStack(alignment: .top) {
            Color.base.ignoresSafeArea()

            VStack(spacing: Spacing.s16) {
                ZStack {
                    Text("誰と撮った？")
                        .textStyle(.headline)
                        .foregroundStyle(Color.textMain)
                    HStack {
                        IconButton(systemName: AppIcon.back.symbolName, label: "戻る", action: onBack)
                        Spacer()
                    }
                }
                Text("一緒に写っている友達を選んでください")
                    .textStyle(.callout)
                    .foregroundStyle(Color.textMain)
                    .padding(.bottom, Spacing.s16)

                ScrollView {
                    VStack(spacing: Spacing.gap) {
                        ForEach(friends.friends) { friend in
                            Button { onPick(friend.id) } label: {
                                HStack(spacing: Spacing.s16) {
                                    Avatar(initial: friend.initial, size: 40)
                                    VStack(alignment: .leading, spacing: Spacing.s4) {
                                        Text(friend.name)
                                            .textStyle(.headline)
                                            .foregroundStyle(Color.textMain)
                                        Text("@\(friend.publicID)")
                                            .textStyle(.caption)
                                            .foregroundStyle(Color.textSub)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, Spacing.s16)
                                .frame(maxWidth: .infinity, minHeight: 76)
                                .glassCard()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.top, Spacing.s8)
        }
    }
}

// MARK: - 15〜18 写真を足す流れ（21 アイコン写真の変更でも使う）

extension View {
    /// 「撮る／ライブラリから選ぶ」のシート（Figma 15・21）→ カメラ（16）かライブラリ（18）→ 写真の確認（17）。
    /// 「完了」を押すと `onDone` に正方形の写真を渡す。
    func photoSourceFlow(
        isPresented: Binding<Bool>,
        title: String,
        cameraCaption: String,
        onDone: @escaping (UIImage) -> Void
    ) -> some View {
        modifier(PhotoSourceFlow(isPresented: isPresented, title: title, cameraCaption: cameraCaption, onDone: onDone))
    }
}

private struct PhotoSourceFlow: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let cameraCaption: String
    let onDone: (UIImage) -> Void

    private enum Source { case camera, library }

    /// 全画面で出しているもの（カメラ、または写真の確認）。
    private enum Stage: Identifiable {
        case camera
        case confirm(UIImage, Source)

        var id: String {
            switch self {
            case .camera: return "camera"
            case .confirm(let image, _): return "confirm-\(ObjectIdentifier(image).hashValue)"
            }
        }
    }

    @State private var stage: Stage?
    @State private var showLibrary = false
    @State private var pickerItem: PhotosPickerItem?
    /// シートや全画面を閉じ終えてから開くもの（閉じる途中で次を出すと、iOSが無視するため）。
    @State private var next: Source?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: openNext) {
                PhotoSourceSheet(
                    title: title,
                    onCamera: { next = .camera; isPresented = false },
                    onLibrary: { next = .library; isPresented = false },
                    onCancel: { isPresented = false }
                )
                .presentationDetents([.height(260)])
                .appSheetStyle()
            }
            .fullScreenCover(item: $stage, onDismiss: openNext) { stage in
                switch stage {
                case .camera:
                    MeetCameraView(
                        caption: cameraCaption,
                        onCaptured: { self.stage = .confirm($0, .camera) },
                        onClose: { self.stage = nil }
                    )
                case .confirm(let image, let source):
                    PhotoConfirmView(
                        image: image,
                        onRetake: {
                            if source == .camera {
                                self.stage = .camera
                            } else {
                                next = .library
                                self.stage = nil
                            }
                        },
                        onDone: { finished in
                            self.stage = nil
                            onDone(finished)
                        }
                    )
                }
            }
            .photosPicker(isPresented: $showLibrary, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                pickerItem = nil
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        stage = .confirm(image.centerSquare(), .library)
                    }
                }
            }
    }

    private func openNext() {
        guard let source = next else { return }
        next = nil
        switch source {
        case .camera: stage = .camera
        case .library: showLibrary = true
        }
    }
}

/// 写真の入手方法を選ぶシート（Figma「15 撮る／ライブラリの選択」「21 アイコン写真の変更」）。
struct PhotoSourceSheet: View {
    let title: String
    let onCamera: () -> Void
    let onLibrary: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.appText)
                .padding(.top, 24)
                .padding(.bottom, 4)
            PrimaryButton(title: "写真を撮る", action: onCamera)
            GlassPillButton(title: "ライブラリから選ぶ", action: onLibrary)
            GlassPillButton(title: "キャンセル", action: onCancel)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - 「はじめまして」の枠

/// 撮影枠に重ねる「はじめまして」の枠（Figma: camera frame、1:1）。
/// 画像は Assets.xcassets の CameraFrame（透過PNG）。まだ入っていなければ、何も重ねない。
enum CameraFrame {
    static let assetName = "CameraFrame"
    static var image: UIImage? { UIImage(named: assetName) }
}

struct CameraFrameOverlay: View {
    var body: some View {
        if CameraFrame.image != nil {
            Image(CameraFrame.assetName)
                .resizable()
                .scaledToFit()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

extension UIImage {
    /// 正方形の写真に、「はじめまして」の枠を重ねた画像を返す。枠の画像が無ければ、そのまま返す。
    func withCameraFrame() -> UIImage {
        guard let frame = CameraFrame.image else { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let side = min(size.width, size.height)
        let canvas = CGSize(width: side, height: side)
        return UIGraphicsImageRenderer(size: canvas, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: canvas))
            frame.draw(in: CGRect(origin: .zero, size: canvas))
        }
    }
}
