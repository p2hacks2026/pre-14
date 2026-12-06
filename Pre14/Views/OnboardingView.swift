import SwiftUI

/// 00 はじめての設定。編集（My → 編集）でも使い回す。見た目はFigma「00 はじめての設定」。
struct OnboardingView: View {
    enum Mode {
        case onboarding
        case edit

        var title: String { self == .onboarding ? "クリオネへようこそ" : "プロフィールを編集" }
        var subtitle: String { self == .onboarding ? "あなたのことを教えてね（あとから変えられます）" : "変更したい項目を直してね" }
        var buttonTitle: String { self == .onboarding ? "はじめる" : "保存" }
    }

    let mode: Mode
    /// 保存に成功したあとに呼ぶ（編集のときは画面を閉じる）。初回は、保存されると画面が切り替わる。
    var onSaved: () -> Void = {}
    @EnvironmentObject private var store: ProfileStore
    @State private var profile: MyProfile
    @State private var isSaving = false
    @State private var errorMessage: String?
    /// 選んだアイコン写真。保存を押すまでは、ProfileStore には入れない。
    @State private var icon: UIImage?
    @State private var didLoadIcon = false
    @State private var showIconPicker = false
    @FocusState private var focused: Field?

    private enum Field: Hashable { case name, id, location, bio }

    init(mode: Mode = .onboarding, profile: MyProfile = MyProfile(), onSaved: @escaping () -> Void = {}) {
        self.mode = mode
        self.onSaved = onSaved
        _profile = State(initialValue: profile)
    }

    var body: some View {
        ZStack {
            ScreenBackground(glows: GlowPreset.onboarding)

            ScrollView {
                VStack(spacing: 12) {
                    Text(mode.title)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Color.appText)
                    Text(mode.subtitle)
                        .font(.system(size: 14))
                        .foregroundStyle(Color.appTextSub)
                        .multilineTextAlignment(.center)

                    avatarPicker
                        .padding(.vertical, 8)

                    nameField
                    idField
                    optionalRow
                    bioField
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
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
            VStack(spacing: 8) {
                if let errorMessage {
                    Text(errorMessage)
                        .font(.system(size: 13))
                        .foregroundStyle(Color.appDanger)
                        .multilineTextAlignment(.center)
                }
                GlassPillButton(title: isSaving ? "保存中…" : mode.buttonTitle) { submit() }
                    .disabled(!profile.isValid || isSaving)
                    .opacity(profile.isValid && !isSaving ? 1 : 0.4)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
    }

    private func submit() {
        focused = nil
        errorMessage = nil
        isSaving = true
        profile.name = profile.name.trimmingCharacters(in: .whitespaces)
        store.save(profile) { result in
            isSaving = false
            switch result {
            case .success:
                if icon !== store.icon { store.setIcon(icon) }
                onSaved()
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: 部品

    /// アイコン（Figma「19 プロフィールの編集」）。押すと「21 アイコン写真の変更」のシートを出す。
    private var avatarPicker: some View {
        VStack(spacing: 8) {
            Button { showIconPicker = true } label: {
                AvatarView(
                    initial: profile.initial.isEmpty ? "？" : profile.initial,
                    colors: (0x5FA8D3, 0xE9E4DA),
                    size: 88,
                    image: icon
                )
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottomTrailing) {
                GlassCircleButton(systemName: "camera.fill", size: 32, tint: .appAccent) { showIconPicker = true }
                    .offset(x: 4, y: 4)
            }
            Button("アイコン写真を変更") { showIconPicker = true }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.appAccent)
                .buttonStyle(.plain)
        }
    }

    private var nameField: some View {
        LabeledField(title: "名前", hint: profile.isNameValid || profile.name.isEmpty ? nil : "\(MyProfile.nameMaxLength)文字以内で入力してね") {
            TextField("", text: $profile.name, prompt: placeholder("なお"))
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
            TextField("", text: $profile.publicID, prompt: placeholder("nao0701"))
                .focused($focused, equals: .id)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.asciiCapable)
                .submitLabel(.next)
                .onSubmit { focused = .location }
                .onChange(of: profile.publicID) { _, value in
                    // 使えない文字は取り除き、20文字までにする
                    let cleaned = String(value.filter { MyProfile.idAllowed.contains($0) }.prefix(MyProfile.idMaxLength))
                    if cleaned != value { profile.publicID = cleaned }
                }
                .glassInput()
        }
    }

    private var optionalRow: some View {
        HStack(alignment: .top, spacing: 10) {
            LabeledField(title: "所在地（任意）") {
                TextField("", text: $profile.location, prompt: placeholder("函館市"))
                    .focused($focused, equals: .location)
                    .submitLabel(.next)
                    .onSubmit { focused = .bio }
                    .glassInput(fontSize: 15)
            }
            LabeledField(title: "星座（任意）") {
                PullDownField(selection: $profile.zodiacSign, options: Zodiac.all, title: "星座")
            }
            LabeledField(title: "MBTI（任意）") {
                PullDownField(selection: $profile.mbti, options: MBTI.all, title: "MBTI")
            }
        }
    }

    private var bioField: some View {
        LabeledField(title: "一言（任意）") {
            TextField("", text: $profile.bio, prompt: placeholder("よろしくね！"))
                .focused($focused, equals: .bio)
                .submitLabel(.done)
                .onSubmit { focused = nil }
                .glassInput()
        }
    }

    private func placeholder(_ text: String) -> Text {
        Text(text).foregroundStyle(Color.appTextSub.opacity(0.7))
    }
}

// MARK: - 入力欄の部品

/// ラベル + 入力欄 +（あれば）補足。
private struct LabeledField<Content: View>: View {
    let title: String
    var hint: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.appTextSub)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            content
            if let hint {
                Text(hint)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.appTextSub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension View {
    /// ガラス風の入力欄（Figma: Input）。
    func glassInput(fontSize: CGFloat = 17) -> some View {
        self
            .font(.system(size: fontSize))
            .foregroundStyle(Color.appText)
            .tint(Color.appAccent)
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// OS標準のプルダウン（Menu + Picker）。空文字 = 未選択。
private struct PullDownField: View {
    @Binding var selection: String
    let options: [String]
    let title: String

    var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                Text("未選択").tag("")
                ForEach(options, id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selection.isEmpty ? "未選択" : selection)
                    .foregroundStyle(selection.isEmpty ? Color.appTextSub.opacity(0.7) : Color.appText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.appTextSub)
            }
            .font(.system(size: 15))
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .glassBackground(RoundedRectangle(cornerRadius: Radius.card))
        }
    }
}

#Preview {
    OnboardingView().environmentObject(ProfileStore.preview)
}
