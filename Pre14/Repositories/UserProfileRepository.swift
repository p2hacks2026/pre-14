import FirebaseFirestore
import Foundation

enum UserProfileRepository {
    static func fetch(
        uid: String,
        completion: @escaping FirestoreRepository.Completion<UserProfile?>
    ) {
        Firebase.db.collection("users").document(uid).getDocument { snapshot, error in
            if let error {
                completion(.failure(error))
                return
            }
            guard let snapshot, snapshot.exists else {
                completion(.success(nil))
                return
            }
            do {
                completion(.success(try UserProfile(document: snapshot)))
            } catch {
                completion(.failure(error))
            }
        }
    }

    static func save(
        _ profile: UserProfile,
        completion: @escaping FirestoreRepository.Completion<Void>
    ) {
        guard Firebase.auth.currentUser?.uid == profile.id else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }
        if let publicID = profile.publicID, !PublicIDPolicy.isValid(publicID) {
            completion(.failure(FirestoreRepositoryError.invalidPublicID))
            return
        }

        let userReference = Firebase.db.collection("users").document(profile.id)
        Firebase.db.runTransaction({ transaction, errorPointer -> Any? in
            do {
                let userSnapshot = try transaction.getDocument(userReference)
                let oldPublicID = userSnapshot.data()?["publicID"] as? String

                let newPublicIDReference = profile.publicID.map {
                    Firebase.db.collection("publicIDs").document($0)
                }
                let newPublicIDSnapshot: DocumentSnapshot?
                if let newPublicIDReference {
                    newPublicIDSnapshot = try transaction.getDocument(newPublicIDReference)
                } else {
                    newPublicIDSnapshot = nil
                }

                let oldPublicIDReference: DocumentReference?
                let oldPublicIDSnapshot: DocumentSnapshot?
                if let oldPublicID, oldPublicID != profile.publicID {
                    let reference = Firebase.db.collection("publicIDs").document(oldPublicID)
                    oldPublicIDReference = reference
                    oldPublicIDSnapshot = try transaction.getDocument(reference)
                } else {
                    oldPublicIDReference = nil
                    oldPublicIDSnapshot = nil
                }

                if let newPublicIDSnapshot, newPublicIDSnapshot.exists,
                   newPublicIDSnapshot.data()?["uid"] as? String != profile.id {
                    throw FirestoreRepositoryError.publicIDTaken
                }
                if let oldPublicIDSnapshot, oldPublicIDSnapshot.exists,
                   oldPublicIDSnapshot.data()?["uid"] as? String != profile.id {
                    throw FirestoreRepositoryError.publicIDMappingMismatch
                }

                if let newPublicIDReference {
                    transaction.setData(["uid": profile.id], forDocument: newPublicIDReference)
                }
                if let oldPublicIDReference {
                    transaction.deleteDocument(oldPublicIDReference)
                }
                transaction.setData(profileData(profile), forDocument: userReference, merge: true)
                return true
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }, completion: { result, error in
            if let error {
                completion(.failure(error))
            } else if result as? Bool == true {
                completion(.success(()))
            } else {
                completion(.failure(FirestoreRepositoryError.missingTransactionResult))
            }
        })
    }

    private static func profileData(_ profile: UserProfile) -> [String: Any] {
        [
            "name": profile.name,
            "iconURL": firestoreValue(profile.iconURL),
            "publicID": firestoreValue(profile.publicID),
            "zodiacSign": firestoreValue(profile.zodiacSign),
            "mbti": firestoreValue(profile.mbti),
            "location": firestoreValue(profile.location),
            "bio": firestoreValue(profile.bio)
        ]
    }

    private static func firestoreValue(_ value: String?) -> Any {
        guard let value else { return NSNull() }
        return value
    }
}
