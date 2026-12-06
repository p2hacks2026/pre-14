import SwiftUI

/// 02 My（プロフィール）。Figma「03 My」からQRは除き、AirDropで友達を招待するボタンにしてある。
struct MyView: View {
    @EnvironmentObject private var store: ProfileStore
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var shareItem: ShareItem?
    @State private var isPreparingInvite = false
    @State private var inviteError: String?

    var body: some View {
        let profile = store.profile ?? MyProfile()

        ZStack(alignment: .top) {
            ScreenBackground(glows: GlowPreset.my)

            VStack(alignment: .leading, spacing: 14) {
                topBar
                header(profile)
                InfoCard(rows: [
                    ("所在地", profile.location),
                    ("星座", profile.zodiacSign),
                    ("MBTI", profile.mbti),
                    ("一言", profile.bio),
                ])
                inviteSection
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .sheet(isPresented: $isEditing) {
            OnboardingView(mode: .edit, profile: profile) { isEditing = false }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items)
                .presentationDetents([.medium, .large])
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            GlassCircleButton(systemName: "xmark") { dismiss() }
            Spacer()
            Button("編集") { isEditing = true }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.appText)
                .padding(.horizontal, 16)
                .frame(height: 34)
                .glassBackground(Capsule())
            GlassCircleButton(systemName: "square.and.arrow.up") { startInvite() }
        }
    }

    private func header(_ profile: MyProfile) -> some View {
        HStack(spacing: 16) {
            AvatarView(initial: profile.initial, colors: (0xFF9B8E, 0xE9E4DA), size: 80, image: store.icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(profile.name)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text("@\(profile.publicID)")
                    .font(.system(size: 15))
                    .foregroundStyle(Color.appTextSub)
            }
        }
        .padding(.top, 8)
    }

    // MARK: AirDropで友達を招待

    private var inviteSection: some View {
        VStack(spacing: 8) {
            GlassPillButton(title: isPreparingInvite ? "招待を準備中…" : "AirDropで友達を招待") { startInvite() }
                .disabled(isPreparingInvite)
            Text("近くの友達に、招待リンクをAirDropで送ります。友達がリンクを開くと、2人のアルバムができます")
                .font(.system(size: 12))
                .foregroundStyle(Color.appTextSub)
                .multilineTextAlignment(.center)
            if let inviteError {
                Text(inviteError)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.appDanger)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, 8)
    }

    /// 招待を作って、共有シート（AirDropを選べる）を出す。
    private func startInvite() {
        guard !isPreparingInvite else { return }
        isPreparingInvite = true
        inviteError = nil
        store.withUID { result in
            guard case .success = result else {
                Task { @MainActor in finishInvite(error: "ログインできませんでした。通信を確認してね") }
                return
            }
            InviteRepository.create { created in
                Task { @MainActor in
                    switch created {
                    case .success(let token):
                        if let url = InviteRepository.url(for: token) {
                            shareItem = ShareItem(items: [url])
                            finishInvite(error: nil)
                        } else {
                            finishInvite(error: "招待リンクを作れませんでした")
                        }
                    case .failure(let error):
                        finishInvite(error: "招待を作れませんでした: \(error.localizedDescription)")
                    }
                }
            }
        }
    }

    private func finishInvite(error: String?) {
        isPreparingInvite = false
        inviteError = error
    }
}

#Preview {
    MyView().environmentObject(ProfileStore.preview)
}
