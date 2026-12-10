import FirebaseFirestore
import Foundation

enum PhotoRepository {
    static func post(
        _ photos: [PhotoUploadInput],
        to albumID: String,
        takenBy: String,
        completion: @escaping FirestoreRepository.Completion<[PhotoSubmissionReceipt]>
    ) {
        guard Firebase.auth.currentUser?.uid == takenBy else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }
        guard !photos.isEmpty, photos.count <= 499 else {
            completion(.failure(FirestoreRepositoryError.invalidPhotoBatch))
            return
        }
        guard photos.allSatisfy({ !$0.jpegData.isEmpty }) else {
            completion(.failure(FirestoreRepositoryError.emptyPhotoData))
            return
        }
        guard photos.allSatisfy({ photo in
            guard let goodPoint = photo.goodPoint else { return true }
            let trimmed = goodPoint.trimmingCharacters(in: .whitespacesAndNewlines)
            return !trimmed.isEmpty && trimmed.count <= 12
        }) else {
            completion(.failure(FirestoreRepositoryError.invalidGoodPoint))
            return
        }

        let pendingPhotos = photos.map { photo in
            let photoID = photo.id ?? UUID().uuidString.lowercased()
            return PhotoUploadTask(
                id: photoID,
                input: photo,
                imagePath: "albums/\(albumID)/photos/\(photoID).jpg"
            )
        }

        PhotoStorageRepository.upload(pendingPhotos) { uploadResult in
            switch uploadResult {
            case .failure(let error):
                completion(.failure(error))
            case .success:
                register(pendingPhotos, in: albumID, takenBy: takenBy) { result in
                    switch result {
                    case .success(let firstPhotoID):
                        let receipts = pendingPhotos.map {
                            PhotoSubmissionReceipt(
                                photoID: $0.id,
                                imagePath: $0.imagePath,
                                isFirstMeeting: $0.id == firstPhotoID
                            )
                        }
                        completion(.success(receipts))
                    case .failure(let registrationError):
                        PhotoStorageRepository.failAfterCleaning(
                            pendingPhotos.map(\.storageReference),
                            originalError: registrationError,
                            completion: completion
                        )
                    }
                }
            }
        }
    }

    /// 既存の写真に、自分のいいところを1つ足す（`goodPoints[自分のUID]` だけを更新）。
    static func addGoodPoint(
        _ word: String,
        photoID: String,
        in albumID: String,
        byUID uid: String,
        completion: @escaping FirestoreRepository.Completion<Void>
    ) {
        guard Firebase.auth.currentUser?.uid == uid else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }
        let trimmed = String(word.trimmingCharacters(in: .whitespacesAndNewlines).prefix(12))
        guard !trimmed.isEmpty else {
            completion(.failure(FirestoreRepositoryError.invalidGoodPoint))
            return
        }

        let albumReference = Firebase.db.collection("albums").document(albumID)
        let photoReference = albumReference.collection("photos").document(photoID)
        Firebase.db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                let albumSnapshot = try transaction.getDocument(albumReference)
                guard albumSnapshot.exists,
                      let memberUIDs = albumSnapshot.data()?["memberUIDs"] as? [String],
                      memberUIDs.contains(uid) else {
                    throw FirestoreRepositoryError.notAlbumMember
                }
                let photoSnapshot = try transaction.getDocument(photoReference)
                guard photoSnapshot.exists else {
                    throw FirestoreRepositoryError.photoNotFound
                }
                let goodPoints = photoSnapshot.data()?["goodPoints"] as? [String: String] ?? [:]
                guard goodPoints[uid] == nil else {
                    throw FirestoreRepositoryError.goodPointAlreadyExists
                }
                transaction.updateData(["goodPoints.\(uid)": trimmed], forDocument: photoReference)
                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }, completion: { _, error in
            if let error { completion(.failure(error)) } else { completion(.success(())) }
        })
    }

    static func fetch(
        in albumID: String,
        completion: @escaping FirestoreRepository.Completion<[Photo]>
    ) {
        Firebase.db.collection("albums").document(albumID)
            .collection("photos")
            .order(by: "capturedAt", descending: true)
            .getDocuments { snapshot, error in
                if let error {
                    completion(.failure(error))
                    return
                }
                do {
                    let photos = try (snapshot?.documents ?? []).map { try Photo(document: $0) }
                    completion(.success(photos))
                } catch {
                    completion(.failure(error))
                }
            }
    }

    /// アルバムの写真をリアルタイムで購読する。相手が投稿・更新するたびに、全件を渡す。
    /// 戻り値の `ListenerRegistration` を `remove()` すると購読をやめる。
    static func listen(
        in albumID: String,
        onChange: @escaping FirestoreRepository.Completion<[Photo]>
    ) -> ListenerRegistration {
        Firebase.db.collection("albums").document(albumID)
            .collection("photos")
            .order(by: "capturedAt", descending: true)
            .addSnapshotListener { snapshot, error in
                if let error {
                    onChange(.failure(error))
                    return
                }
                do {
                    let photos = try (snapshot?.documents ?? []).map { try Photo(document: $0) }
                    onChange(.success(photos))
                } catch {
                    onChange(.failure(error))
                }
            }
    }

    private static func register(
        _ photos: [PhotoUploadTask],
        in albumID: String,
        takenBy: String,
        completion: @escaping FirestoreRepository.Completion<String>
    ) {
        let albumReference = Firebase.db.collection("albums").document(albumID)
        Firebase.db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                let albumSnapshot = try transaction.getDocument(albumReference)
                guard albumSnapshot.exists,
                      let memberUIDs = albumSnapshot.data()?["memberUIDs"] as? [String] else {
                    throw FirestoreRepositoryError.albumNotFound
                }
                guard memberUIDs.contains(takenBy) else {
                    throw FirestoreRepositoryError.notAlbumMember
                }

                let existingFirstPhotoID = albumSnapshot.data()?["firstPhotoID"] as? String
                let firstPhotoID = existingFirstPhotoID ?? photos[0].id
                var albumUpdates: [String: Any] = [
                    "lastUpdatedAt": FieldValue.serverTimestamp()
                ]
                if existingFirstPhotoID == nil {
                    albumUpdates["firstPhotoID"] = firstPhotoID
                }
                transaction.updateData(albumUpdates, forDocument: albumReference)

                for photo in photos {
                    let photoReference = albumReference
                        .collection("photos")
                        .document(photo.id)
                    var data: [String: Any] = [
                        "imagePath": photo.imagePath,
                        "capturedAt": Timestamp(date: photo.input.capturedAt),
                        "postedAt": FieldValue.serverTimestamp(),
                        "postedByUID": takenBy,
                        "isFirstMeeting": photo.id == firstPhotoID
                    ]
                    let goodPoints: [String: String]
                    if let goodPoint = photo.input.goodPoint {
                        let trimmed = goodPoint.trimmingCharacters(in: .whitespacesAndNewlines)
                        goodPoints = [takenBy: trimmed]
                    } else {
                        goodPoints = [:]
                    }
                    data["goodPoints"] = goodPoints
                    transaction.setData(data, forDocument: photoReference)
                }

                return firstPhotoID
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }, completion: { result, error in
            if let error {
                completion(.failure(error))
            } else if let firstPhotoID = result as? String {
                completion(.success(firstPhotoID))
            } else {
                completion(.failure(FirestoreRepositoryError.missingTransactionResult))
            }
        })
    }

}
