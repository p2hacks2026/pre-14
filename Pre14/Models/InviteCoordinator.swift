import Foundation
import SwiftUI

/// AirDropで受け取った招待リンクを処理する。
/// 流れ: リンクを開く → （設定がまだなら、設定が終わるまで待つ）→ 招待を受ける → アルバムを作る →
///       「友達と交換」の表示（`session`）を約1.5秒出す → その友達のプロフィールを開く（`openFriendID`）。
@MainActor
final class InviteCoordinator: ObservableObject {
    struct Session: Identifiable {
        let friendID: String
        var id: String { friendID }
    }

    /// 受け取った招待。設定の途中でアプリを閉じても残るよう、端末に保存する。
    @Published private(set) var pendingToken: String? {
        didSet { defaults.set(pendingToken, forKey: Self.tokenKey) }
    }
    @Published private(set) var isProcessing = false
    @Published var session: Session?
    /// ホームが開く友達のプロフィール（友達ID = アルバムID）。開いたら、ホームが nil に戻す。
    @Published var openFriendID: String?
    @Published var errorMessage: String?

    private static let tokenKey = "pendingInviteToken"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        pendingToken = defaults.string(forKey: Self.tokenKey)
    }

    /// `pre14://invite?token=...` を受け取る。ほかのURLは無視する。
    func handle(_ url: URL) {
        guard let token = InviteRepository.token(from: url) else { return }
        pendingToken = token
    }

    /// 受け取った招待があり、設定も終わっていれば、処理する。
    func processPending(profileReady: Bool, store: ProfileStore, friends: FriendsStore) {
        guard profileReady, let token = pendingToken, !isProcessing else { return }
        isProcessing = true
        store.withUID { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                switch result {
                case .failure(let error):
                    self.finish(error: error, token: token)
                case .success(let uid):
                    friends.acceptInvite(token: token, myUID: uid) { accepted in
                        Task { @MainActor in
                            switch accepted {
                            case .failure(let error):
                                self.finish(error: error, token: token)
                            case .success(let friendID):
                                self.clear(token)
                                self.isProcessing = false
                                self.session = Session(friendID: friendID)
                            }
                        }
                    }
                }
            }
        }
    }

    /// 処理した招待と同じときだけ消す（処理中に別のリンクが届いていたら残す）。
    private func clear(_ token: String) {
        if pendingToken == token { pendingToken = nil }
    }

    private func finish(error: Error, token: String) {
        clear(token)
        isProcessing = false
        errorMessage = error.localizedDescription
    }
}
