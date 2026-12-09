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

        let pendingPhotos = photos.map { photo in
            let photoID = UUID().uuidString.lowercased()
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
                                isFirst: $0.id == firstPhotoID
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
                    var photoData: [String: Any] = [
                        "imagePath": photo.imagePath,
                        "capturedAt": Timestamp(date: photo.input.capturedAt),
                        "takenBy": takenBy,
                        "isFirst": photo.id == firstPhotoID
                    ]
                    if let goodPoint = photo.input.goodPoint?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                       !goodPoint.isEmpty,
                       goodPoint.count <= 12 {
                    } else {
                        photoData["goodPoints"] = [String: String]()
                    }
                    transaction.setData(photoData, forDocument: photoReference)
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

    static func addGoodPoint(
        _ text: String,
        to photoID: String,
        in albumID: String,
        writtenByUID: String,
        completion: @escaping FirestoreRepository.Completion<Void>
    ) {
        guard Firebase.auth.currentUser?.uid == writtenByUID else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 12 else {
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
                      memberUIDs.contains(writtenByUID) else {
                    throw FirestoreRepositoryError.notAlbumMember
                }
                let photoSnapshot = try transaction.getDocument(photoReference)
                guard photoSnapshot.exists else {
                    throw FirestoreRepositoryError.photoNotFound
                }
                let goodPoints = photoSnapshot.data()?["goodPoints"] as? [String: String] ?? [:]
                guard goodPoints[writtenByUID] == nil else {
                    throw FirestoreRepositoryError.goodPointAlreadyExists
                }
                transaction.updateData([
                    "goodPoints.\(writtenByUID)": trimmed
                ], forDocument: photoReference)
                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }, completion: { _, error in
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        })
    }
}
