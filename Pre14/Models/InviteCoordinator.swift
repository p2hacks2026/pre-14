import Foundation
import SwiftUI

/// AirDropで受け取った招待リンクを処理する。
/// 流れ: リンクを開く → （設定がまだなら、設定が終わるまで待つ）→ 招待を受ける → アルバムを作る →
///       「はじめましてカメラ」の画面（`session`）を出す → 送り終わったら、そのアルバムを開く（`openAlbumID`）。
@MainActor
final class InviteCoordinator: ObservableObject {
    struct Session: Identifiable {
        let friendID: String
        var id: String { friendID }
    }

    @Published private(set) var pendingToken: String?
    @Published private(set) var isProcessing = false
    @Published var session: Session?
    /// ホームが開くアルバム。開いたら、ホームが nil に戻す。
    @Published var openAlbumID: String?
    @Published var errorMessage: String?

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
                    self.finish(error: error)
                case .success(let uid):
                    friends.acceptInvite(token: token, myUID: uid) { accepted in
                        Task { @MainActor in
                            switch accepted {
                            case .failure(let error):
                                self.finish(error: error)
                            case .success(let friendID):
                                self.pendingToken = nil
                                self.isProcessing = false
                                self.session = Session(friendID: friendID)
                            }
                        }
                    }
                }
            }
        }
    }

    private func finish(error: Error) {
        pendingToken = nil
        isProcessing = false
        errorMessage = error.localizedDescription
    }
}
