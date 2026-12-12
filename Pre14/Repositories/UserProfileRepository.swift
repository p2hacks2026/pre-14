import FirebaseFirestore
import FirebaseStorage
import Foundation
import UIKit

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

    /// 友達のアイコン写真を読み込む（`users/{uid}/icon.jpg`、2MBまで）。
    static func downloadIcon(
        uid: String,
        completion: @escaping FirestoreRepository.Completion<Data>
    ) {
        Firebase.storage.reference(withPath: "users/\(uid)/icon.jpg")
            .getData(maxSize: 2 * 1024 * 1024) { data, error in
                if let data {
                    completion(.success(data))
                } else {
                    completion(.failure(error ?? FirestoreRepositoryError.missingTransactionResult))
                }
            }
    }

    /// 自分が書いた言葉の累計（全部の友達ぶん）を、自分のプロフィールに保存する。友達のプロフィールの「！ 見つけた」に出る。
    static func setFoundCount(
        _ count: Int,
        uid: String,
        completion: @escaping FirestoreRepository.Completion<Void>
    ) {
        guard Firebase.auth.currentUser?.uid == uid else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }
        Firebase.db.collection("users").document(uid).updateData(["foundCount": count]) { error in
            if let error { completion(.failure(error)) } else { completion(.success(())) }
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
                    Firebase.db.collection("publicIDs").document(PublicIDPolicy.key(for: $0))
                }
                let newPublicIDSnapshot: DocumentSnapshot?
                if let newPublicIDReference {
                    newPublicIDSnapshot = try transaction.getDocument(newPublicIDReference)
                } else {
                    newPublicIDSnapshot = nil
                }

                let oldPublicIDReference: DocumentReference?
                let oldPublicIDSnapshot: DocumentSnapshot?
                if let oldPublicID,
                   PublicIDPolicy.key(for: oldPublicID) != profile.publicID.map(PublicIDPolicy.key(for:)) {
                    let reference = Firebase.db.collection("publicIDs").document(PublicIDPolicy.key(for: oldPublicID))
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

    /// アイコンの長い辺の大きさ（px）。表示は最大でも 88pt なので、3倍でも足りる大きさにする。
    static let iconMaxPixel: CGFloat = 512

    /// アイコン写真を `users/{uid}/icon.jpg` に上げて、ダウンロードURLを返す。毎回同じ場所に上書きする。
    static func uploadIcon(
        _ image: UIImage,
        uid: String,
        completion: @escaping FirestoreRepository.Completion<String>
    ) {
        guard Firebase.auth.currentUser?.uid == uid else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }
        guard let data = resized(image, maxPixel: iconMaxPixel).jpegData(compressionQuality: 0.85) else {
            completion(.failure(UserIconError.encodingFailed))
            return
        }
        let reference = Firebase.storage.reference(withPath: "users/\(uid)/icon.jpg")
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        reference.putData(data, metadata: metadata) { _, error in
            if let error {
                completion(.failure(error))
                return
            }
            reference.downloadURL { url, error in
                if let url {
                    completion(.success(url.absoluteString))
                } else {
                    completion(.failure(error ?? UserIconError.missingDownloadURL))
                }
            }
        }
    }

    private static func resized(_ image: UIImage, maxPixel: CGFloat) -> UIImage {
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let longSide = max(pixelSize.width, pixelSize.height)
        guard longSide > maxPixel else { return image }
        let ratio = maxPixel / longSide
        let size = CGSize(width: (pixelSize.width * ratio).rounded(), height: (pixelSize.height * ratio).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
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

enum UserIconError: LocalizedError {
    case encodingFailed
    case missingDownloadURL

    var errorDescription: String? {
        switch self {
        case .encodingFailed: "アイコン写真を保存できる形に変換できませんでした。"
        case .missingDownloadURL: "アイコン写真のURLを取得できませんでした。"
        }
    }
}
