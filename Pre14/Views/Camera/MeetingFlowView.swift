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
                onCaptured: { step = .confirm($0) },
                onClose: { dismiss() }
            )
        case .confirm(let image):
            PhotoConfirmView(
                image: image,
                onRetake: { step = .camera },
                onDone: { step = .greeting($0) }
            )
        case .greeting(let image):
            GreetingView(image: image, friendName: friendName) { greeting in
                friends.sendFirstPhoto(image, greeting: greeting, to: friendID, myUID: profileStore.uid)
                invites.openAlbumID = friendID
                dismiss()
            }
        }
    }
}

// MARK: - 11 はじめましてカメラ

struct MeetCameraView: View {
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
            Text("2人で写って、はじめましての1枚を撮ろう")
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
        .aspectRatio(1, contentMode: .fit)
        .clipped()
    }

    private var controls: some View {
        HStack {
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Text("ライブラリ")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.appText)
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .glassBackground(Capsule())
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
            GlassCircleButton(systemName: "arrow.triangle.2.circlepath", size: 44) { camera.flip() }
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
    let onRetake: () -> Void
    let onDone: (UIImage) -> Void
    @State private var image: UIImage

    init(image: UIImage, onRetake: @escaping () -> Void, onDone: @escaping (UIImage) -> Void) {
        _image = State(initialValue: image)
        self.onRetake = onRetake
        self.onDone = onDone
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
                Text("向きがちがうときは「回転」で直せます")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.appText)
                    .padding(.top, 12)
                Spacer(minLength: 0)

                HStack(spacing: 12) {
                    GlassPillButton(title: "やり直す", action: onRetake)
                    PrimaryButton(title: "完了") { onDone(image) }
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
