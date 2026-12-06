import CryptoKit
import FirebaseFirestore
import Foundation

enum AlbumRepository {
    static func pairKey(for firstUID: String, and secondUID: String) throws -> String {
        guard !firstUID.isEmpty, !secondUID.isEmpty, firstUID != secondUID else {
            throw FirestoreRepositoryError.invalidMemberPair
        }

        let canonicalPair = [firstUID, secondUID]
            .sorted()
            .map { "\($0.utf8.count):\($0)" }
            .joined()
        let digest = SHA256.hash(data: Data(canonicalPair.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func createOrGet(
        for firstUID: String,
        and secondUID: String,
        metAt: Date,
        completion: @escaping FirestoreRepository.Completion<String>
    ) {
        let memberUIDs = [firstUID, secondUID].sorted()
        guard let currentUID = Firebase.auth.currentUser?.uid else {
            completion(.failure(FirestoreRepositoryError.authenticationRequired))
            return
        }
        guard memberUIDs.contains(currentUID) else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }

        let albumID: String
        do {
            albumID = try pairKey(for: firstUID, and: secondUID)
        } catch {
            completion(.failure(error))
            return
        }

        let albumReference = Firebase.db.collection("albums").document(albumID)
        Firebase.db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(albumReference)
                if snapshot.exists {
                    guard let storedUIDs = snapshot.data()?["memberUIDs"] as? [String],
                          storedUIDs == memberUIDs else {
                        throw FirestoreRepositoryError.albumPairMismatch
                    }
                    return albumID
                }

                transaction.setData([
                    "memberUIDs": memberUIDs,
                    "metAt": Timestamp(date: metAt),
                    "firstPhotoID": NSNull(),
                    "lastUpdatedAt": NSNull()
                ], forDocument: albumReference)
                return albumID
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }, completion: { result, error in
            if let error {
                completion(.failure(error))
            } else if let albumID = result as? String {
                completion(.success(albumID))
            } else {
                completion(.failure(FirestoreRepositoryError.missingTransactionResult))
            }
        })
    }

    static func fetch(
        for uid: String,
        completion: @escaping FirestoreRepository.Completion<[Album]>
    ) {
        Firebase.db.collection("albums")
            .whereField("memberUIDs", arrayContains: uid)
            .order(by: "lastUpdatedAt", descending: true)
            .getDocuments { snapshot, error in
                if let error {
                    completion(.failure(error))
                    return
                }
                do {
                    let albums = try (snapshot?.documents ?? []).map { try Album(document: $0) }
                    completion(.success(albums))
                } catch {
                    completion(.failure(error))
                }
            }
    }
}
