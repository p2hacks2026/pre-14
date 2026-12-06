import SwiftUI

/// 02 My（プロフィール）。Figma「02 My」からQRは除いてある（招待はAirDropのリンク）。
struct MyView: View {
    @EnvironmentObject private var store: ProfileStore
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false

    var body: some View {
        let profile = store.profile ?? UserProfile()

        ZStack(alignment: .top) {
            ScreenBackground(glows: GlowPreset.my)

            VStack(alignment: .leading, spacing: 14) {
                topBar
                header(profile)
                infoCard(profile)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .sheet(isPresented: $isEditing) {
            OnboardingView(mode: .edit, profile: profile) { updated in
                store.save(updated)
                isEditing = false
            }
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
            // TODO: 招待リンクのAirDrop共有（招待のタスクで実装）
            GlassCircleButton(systemName: "square.and.arrow.up") {}
        }
    }

    private func header(_ profile: UserProfile) -> some View {
        HStack(spacing: 16) {
            AvatarView(initial: profile.initial, colors: (0xFF9B8E, 0xE9E4DA), size: 80)
            VStack(alignment: .leading, spacing: 2) {
                Text(profile.name)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.appText)
                Text("@\(profile.userID)")
                    .font(.system(size: 15))
                    .foregroundStyle(Color.appTextSub)
            }
        }
        .padding(.top, 8)
    }

    private func infoCard(_ profile: UserProfile) -> some View {
        let rows: [(String, String)] = [
            ("所在地", profile.location),
            ("星座", profile.zodiac),
            ("MBTI", profile.mbti),
            ("一言", profile.bio),
        ]
        return VStack(spacing: 0) {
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

#Preview {
    MyView().environmentObject(ProfileStore.preview)
}
