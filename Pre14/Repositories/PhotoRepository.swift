import FirebaseFirestore
import Foundation

enum PhotoRepository {
    static func post(
        _ photos: [PhotoUploadInput],
        to albumID: String,
        postedByUID: String,
        completion: @escaping FirestoreRepository.Completion<[PhotoSubmissionReceipt]>
    ) {
        guard Firebase.auth.currentUser?.uid == postedByUID else {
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
                register(pendingPhotos, in: albumID, postedByUID: postedByUID) { result in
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
        postedByUID: String,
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
                guard memberUIDs.contains(postedByUID) else {
                    throw FirestoreRepositoryError.notAlbumMember
                }

                let existingFirstPhotoID = albumSnapshot.data()?["firstPhotoID"] as? String
                let firstPhotoID = existingFirstPhotoID ?? photos[0].id
                var albumUpdates: [String: Any] = [
                    "lastUpdatedAt": FieldValue.serverTimestamp()
                ]
                if existingFirstPhotoID == nil {
                    albumUpdates["firstPhotoID"] = firstPhotoID
                    // 出会った日時は、「はじめましての1枚」を撮った日時にする
                    albumUpdates["metAt"] = Timestamp(date: photos[0].input.capturedAt)
                }
                transaction.updateData(albumUpdates, forDocument: albumReference)

                for photo in photos {
                    let photoReference = albumReference
                        .collection("photos")
                        .document(photo.id)
                    var fields: [String: Any] = [
                        "imagePath": photo.imagePath,
                        "capturedAt": Timestamp(date: photo.input.capturedAt),
                        "postedAt": FieldValue.serverTimestamp(),
                        "postedByUID": postedByUID,
                        "isFirstMeeting": photo.id == firstPhotoID
                    ]
                    // いいところ発見: 写っている人（相手）とひと言。相手はアルバムの2人のどちらか
                    if let subjectUID = photo.input.subjectUID, memberUIDs.contains(subjectUID) {
                        fields["subjectUID"] = subjectUID
                    }
                    if let caption = photo.input.caption, !caption.isEmpty {
                        fields["caption"] = caption
                    }
                    transaction.setData(fields, forDocument: photoReference)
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
