import FirebaseFirestore

enum CommentRepository {
    static func add(
        _ text: String,
        to photoID: String,
        in albumID: String,
        postedByUID: String,
        completion: @escaping FirestoreRepository.Completion<String>
    ) {
        guard Firebase.auth.currentUser?.uid == postedByUID else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }

        let albumReference = Firebase.db.collection("albums").document(albumID)
        let photoReference = albumReference.collection("photos").document(photoID)
        let commentReference = photoReference.collection("comments").document()
        Firebase.db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                let albumSnapshot = try transaction.getDocument(albumReference)
                guard albumSnapshot.exists,
                      let memberUIDs = albumSnapshot.data()?["memberUIDs"] as? [String] else {
                    throw FirestoreRepositoryError.albumNotFound
                }
                guard memberUIDs.contains(postedByUID) else {
                    throw FirestoreRepositoryError.notAlbumMember
                }
                let photoSnapshot = try transaction.getDocument(photoReference)
                guard photoSnapshot.exists else {
                    throw FirestoreRepositoryError.photoNotFound
                }

                transaction.setData([
                    "postedByUID": postedByUID,
                    "text": text,
                    "postedAt": FieldValue.serverTimestamp()
                ], forDocument: commentReference)
                return commentReference.documentID
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }, completion: { result, error in
            if let error {
                completion(.failure(error))
            } else if let commentID = result as? String {
                completion(.success(commentID))
            } else {
                completion(.failure(FirestoreRepositoryError.missingTransactionResult))
            }
        })
    }

    static func fetch(
        for photoID: String,
        in albumID: String,
        completion: @escaping FirestoreRepository.Completion<[PhotoComment]>
    ) {
        Firebase.db.collection("albums").document(albumID)
            .collection("photos").document(photoID)
            .collection("comments")
            .order(by: "postedAt")
            .getDocuments { snapshot, error in
                if let error {
                    completion(.failure(error))
                    return
                }
                do {
                    let comments = try (snapshot?.documents ?? []).map { try PhotoComment(document: $0) }
                    completion(.success(comments))
                } catch {
                    completion(.failure(error))
                }
            }
    }
}
