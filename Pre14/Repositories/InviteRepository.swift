import FirebaseFirestore
import Foundation

/// 友達招待（AirDropで送るリンク）。Firestoreの `invites/{token}` を読み書きする。
/// リンクは `pre14://invite?token=XXXX`。
enum InviteRepository {
    static let scheme = "pre14"
    static let host = "invite"
    private static let lifetime: TimeInterval = 7 * 24 * 60 * 60
    // 読み間違えやすい文字（0/O、1/I/L）は入れない
    private static let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    static func url(for token: String) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        return components.url
    }

    /// `pre14://invite?token=XXXX` からトークンを取り出す。違う形式なら nil。
    static func token(from url: URL) -> String? {
        guard url.scheme == scheme, url.host == host,
              let token = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "token" })?.value,
              !token.isEmpty, token.count <= 32,
              token.allSatisfy({ $0.isLetter || $0.isNumber }) else { return nil }
        return token
    }

    /// 招待を作る（自分のUIDで）。成功すると、共有するトークンを返す。
    static func create(completion: @escaping FirestoreRepository.Completion<String>) {
        guard let uid = Firebase.auth.currentUser?.uid else {
            completion(.failure(FirestoreRepositoryError.authenticationRequired))
            return
        }
        let token = String((0..<12).map { _ in alphabet.randomElement() ?? "A" })
        Firebase.db.collection("invites").document(token).setData([
            "inviterUID": uid,
            "createdAt": FieldValue.serverTimestamp(),
            "expiresAt": Timestamp(date: Date().addingTimeInterval(lifetime)),
            "usedByUID": NSNull(),
        ]) { error in
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(token))
            }
        }
    }

    /// 招待を受ける（自分のUIDで）。成功すると、招待した人のUIDを返す。
    /// 同じ人が同じ招待をもう一度開いても成功する。別の人が使った招待・期限切れ・自分の招待は失敗。
    static func accept(token: String, completion: @escaping FirestoreRepository.Completion<String>) {
        guard let uid = Firebase.auth.currentUser?.uid else {
            completion(.failure(FirestoreRepositoryError.authenticationRequired))
            return
        }
        let reference = Firebase.db.collection("invites").document(token)
        Firebase.db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(reference)
                guard snapshot.exists, let data = snapshot.data(),
                      let inviterUID = data["inviterUID"] as? String else {
                    throw InviteError.notFound
                }
                guard inviterUID != uid else { throw InviteError.ownInvite }
                if let expiresAt = (data["expiresAt"] as? Timestamp)?.dateValue(), expiresAt < Date() {
                    throw InviteError.expired
                }
                if let usedBy = data["usedByUID"] as? String, usedBy != uid {
                    throw InviteError.alreadyUsed
                }
                if data["usedByUID"] as? String == nil {
                    transaction.updateData(["usedByUID": uid, "usedAt": FieldValue.serverTimestamp()], forDocument: reference)
                }
                return inviterUID
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }, completion: { result, error in
            if let error {
                completion(.failure(error))
            } else if let inviterUID = result as? String {
                completion(.success(inviterUID))
            } else {
                completion(.failure(FirestoreRepositoryError.missingTransactionResult))
            }
        })
    }
}

enum InviteError: LocalizedError {
    case notFound
    case ownInvite
    case expired
    case alreadyUsed

    var errorDescription: String? {
        switch self {
        case .notFound: return "この招待は見つかりませんでした。もう一度、送ってもらってね。"
        case .ownInvite: return "自分の招待リンクは使えません。友達に送ってね。"
        case .expired: return "この招待は期限が切れています。もう一度、送ってもらってね。"
        case .alreadyUsed: return "この招待は、すでに使われています。"
        }
    }
}
