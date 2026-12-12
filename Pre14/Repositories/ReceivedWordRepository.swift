import FirebaseFirestore
import Foundation

/// 友達のプロフィールに並べる「もらった言葉」。
/// 写真は2人だけのままで、言葉だけを `users/{相手のUID}/receivedWords/{アルバムID}_{写真ID}` に公開する。
enum ReceivedWordRepository {
    /// 自分が写真に書いた言葉を、相手の「もらった言葉」に足す。すでにあれば何もしない。
    static func publish(
        word: String,
        photoID: String,
        albumID: String,
        toUID: String,
        fromUID: String,
        completion: @escaping FirestoreRepository.Completion<Void>
    ) {
        guard Firebase.auth.currentUser?.uid == fromUID else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }
        let reference = Firebase.db.collection("users").document(toUID)
            .collection("receivedWords").document("\(albumID)_\(photoID)")
        Firebase.db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                if try transaction.getDocument(reference).exists { return nil }
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
            transaction.setData([
                "word": word,
                "fromUID": fromUID,
                "createdAt": FieldValue.serverTimestamp(),
            ], forDocument: reference)
            return nil
        }, completion: { _, error in
            if let error { completion(.failure(error)) } else { completion(.success(())) }
        })
    }

    /// そのユーザーがもらった言葉を、新しい順に読む。書いた人は渡さない（言葉だけ）。
    static func fetch(
        for uid: String,
        limit: Int = 60,
        completion: @escaping FirestoreRepository.Completion<[String]>
    ) {
        Firebase.db.collection("users").document(uid).collection("receivedWords")
            .order(by: "createdAt", descending: true)
            .limit(to: limit)
            .getDocuments { snapshot, error in
                if let error {
                    completion(.failure(error))
                    return
                }
                let words = (snapshot?.documents ?? []).compactMap { $0.data()["word"] as? String }
                completion(.success(words))
            }
    }
}
