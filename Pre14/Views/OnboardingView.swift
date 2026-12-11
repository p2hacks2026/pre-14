import SwiftUI

/// 00 はじめての設定。編集（My → 編集）でも使い回す。見た目はFigma Prototype v2「00 はじめての設定」。
/// 入力するのは、アイコン写真・名前・IDの3つだけ（v2で所在地・星座・MBTI・一言はなくした）。
struct OnboardingView: View {
    enum Mode {
        case onboarding
        case edit

        var title: String { self == .onboarding ? "¡Charmicle!へようこそ" : "プロフィールを編集" }
        var subtitle: String { self == .onboarding ? "あなたのことを教えてね（あとから変えられます）" : "変更したい項目を直してね" }
        var buttonTitle: String { self == .onboarding ? "はじめる" : "保存" }
    }

    let mode: Mode
    /// 保存に成功したあとに呼ぶ（編集のときは画面を閉じる）。初回は、保存されると画面が切り替わる。
    var onSaved: () -> Void = {}
    /// ×ボタン（編集のときだけ出る）を押したときに呼ぶ。
    var onClose: (() -> Void)?
    @EnvironmentObject private var store: ProfileStore
    @State private var profile: MyProfile
    @State private var isSaving = false
    @State private var errorMessage: String?
    /// 選んだアイコン写真。保存を押すまでは、ProfileStore には入れない。
    @State private var icon: UIImage?
    @State private var didLoadIcon = false
    @State private var showIconPicker = false
    @FocusState private var focused: Field?

    private enum Field: Hashable { case name, id }

    init(mode: Mode = .onboarding, profile: MyProfile = MyProfile(), onSaved: @escaping () -> Void = {}, onClose: (() -> Void)? = nil) {
        self.mode = mode
        self.onSaved = onSaved
        self.onClose = onClose
        _profile = State(initialValue: profile)
    }

    var body: some View {
        ZStack {
            AppBackground(glow: .onboarding)

            ScrollView {
                VStack(spacing: Spacing.gap) {
                    Text(mode.title)
                        .textStyle(.titleMedium)
                        .foregroundStyle(Color.textMain)
                    if mode == .onboarding {
                        Text(mode.subtitle)
                            .textStyle(.body)
                            .foregroundStyle(Color.textSub)
                            .multilineTextAlignment(.center)
                    }

                    avatarPicker
                        .padding(.vertical, Spacing.s8)
                    if mode == .edit {
                        Button("アイコン写真を変更") { showIconPicker = true }
                            .textStyle(.callout)
                            .foregroundStyle(Color.accent)
                            .frame(minHeight: 44)
                    }

                    nameField
                    idField
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.s24)
            }
            .scrollDismissesKeyboard(.interactively)
            .overlay(alignment: .topLeading) {
                if mode == .edit, let onClose {
                    IconButton(systemName: AppIcon.close.symbolName, label: "閉じる", action: onClose)
                        .padding(.horizontal, Spacing.screen)
                        .padding(.top, Spacing.s8)
                }
            }
        }
        .onAppear {
            guard !didLoadIcon else { return }
            didLoadIcon = true
            icon = store.icon
        }
        .photoSourceFlow(isPresented: $showIconPicker, title: "アイコン写真を変更", cameraCaption: "アイコンにする写真を撮ろう") { image in
            icon = image
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: Spacing.s8) {
                if let errorMessage {
                    Text(errorMessage)
                        .textStyle(.callout)
                        .foregroundStyle(Color.danger)
                        .multilineTextAlignment(.center)
                }
                AppButton(title: isSaving ? "保存中…" : mode.buttonTitle) { submit() }
                    .disabled(!profile.isValid || isSaving)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.s8)
        }
    }

    private func submit() {
        focused = nil
        errorMessage = nil
        isSaving = true
        profile.name = profile.name.trimmingCharacters(in: .whitespaces)
        // アイコンを選び直したときだけ、Storageへ上げる
        let newIcon = icon !== store.icon ? icon : nil
        store.save(profile, newIcon: newIcon) { result in
            isSaving = false
            switch result {
            case .success:
                if let newIcon { store.setIcon(newIcon) }
                onSaved()
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: 部品

    /// アイコン（Figma「00 はじめての設定」の Avatar picker）。88ptのアバターに40ptのカメラボタンを重ねる。
    /// どちらを押しても「21 アイコン写真の変更」のシートを出す。
    private var avatarPicker: some View {
        Button { showIconPicker = true } label: {
            Avatar(
                initial: profile.initial.isEmpty ? "？" : profile.initial,
                image: icon.map { Image(uiImage: $0) },
                size: 88
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("アイコン写真")
        .accessibilityHint("押すとアイコン写真を変更できます")
        .overlay(alignment: .bottomTrailing) {
            IconButton(systemName: AppIcon.camera.symbolName, label: "アイコン写真を変更", size: 40) { showIconPicker = true }
                .offset(x: Spacing.s4, y: Spacing.s4)
        }
    }

    private var nameField: some View {
        LabeledField(title: "名前", hint: profile.isNameValid || profile.name.isEmpty ? nil : "\(MyProfile.nameMaxLength)文字以内で入力してね") {
            TextField("", text: $profile.name, prompt: placeholder("名前を入れてね"))
                .focused($focused, equals: .name)
                .submitLabel(.next)
                .onSubmit { focused = .id }
                .onChange(of: profile.name) { _, value in
                    if value.count > MyProfile.nameMaxLength { profile.name = String(value.prefix(MyProfile.nameMaxLength)) }
                }
                .glassInput()
        }
    }

    private var idField: some View {
        LabeledField(
            title: "ID",
            hint: profile.publicID.isEmpty || profile.isIDValid ? "5〜20文字（英数字・ . _ - が使えます）" : "5文字以上で、英数字・ . _ - だけ使えます"
        ) {
            TextField("", text: $profile.publicID, prompt: placeholder("IDを入れてね"))
                .focused($focused, equals: .id)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.asciiCapable)
                .submitLabel(.done)
                .onSubmit { focused = nil }
                .onChange(of: profile.publicID) { _, value in
                    // 使えない文字は取り除き、20文字までにする
                    let cleaned = String(value.filter { MyProfile.idAllowed.contains($0) }.prefix(MyProfile.idMaxLength))
                    if cleaned != value { profile.publicID = cleaned }
                }
                .glassInput()
        }
    }

    private func placeholder(_ text: String) -> Text {
        Text(text).foregroundStyle(Color.textSub)
    }
}

// MARK: - 入力欄の部品

/// ラベル + 入力欄 +（あれば）補足。
private struct LabeledField<Content: View>: View {
    let title: String
    var hint: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s8) {
            Text(title)
                .textStyle(.label)
                .foregroundStyle(Color.textSub)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            content
            if let hint {
                Text(hint)
                    .textStyle(.captionSmall)
                    .foregroundStyle(Color.textSub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension View {
    /// ガラス風の入力欄（Figma: InputField と同じ見た目。フォーカスの移動と補足のために、ここで組み立てる）。
    func glassInput() -> some View {
        self
            .textStyle(.body)
            .foregroundStyle(Color.textMain)
            .tint(Color.accent)
            .padding(.horizontal, Spacing.s16)
            .frame(minHeight: 48)
            .glassSurface(in: RoundedRectangle(cornerRadius: Radius.md))
    }
}

#Preview {
    OnboardingView().environmentObject(ProfileStore.preview)
}
