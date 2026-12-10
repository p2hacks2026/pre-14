import FirebaseFirestore
import Foundation

enum FirestoreRepository {
    typealias Completion<Value> = (Result<Value, Error>) -> Void

    static func pairKey(for firstUID: String, and secondUID: String) throws -> String {
        try AlbumRepository.pairKey(for: firstUID, and: secondUID)
    }

    static func saveUserProfile(_ profile: UserProfile, completion: @escaping Completion<Void>) {
        UserProfileRepository.save(profile, completion: completion)
    }

    static func fetchUserProfile(
        uid: String,
        completion: @escaping Completion<UserProfile?>
    ) {
        UserProfileRepository.fetch(uid: uid, completion: completion)
    }

    static func createOrGetAlbum(
        for firstUID: String,
        and secondUID: String,
        metAt: Date,
        completion: @escaping Completion<String>
    ) {
        AlbumRepository.createOrGet(
            for: firstUID,
            and: secondUID,
            metAt: metAt,
            completion: completion
        )
    }

    static func postPhotos(
        _ photos: [PhotoUploadInput],
        to albumID: String,
        postedByUID: String,
        completion: @escaping Completion<[PhotoSubmissionReceipt]>
    ) {
        PhotoRepository.post(
            photos,
            to: albumID,
            takenBy: postedByUID,
            completion: completion
        )
    }

    static func fetchAlbums(for uid: String, completion: @escaping Completion<[Album]>) {
        AlbumRepository.fetch(for: uid, completion: completion)
    }

    static func listenPhotos(
        in albumID: String,
        onChange: @escaping Completion<[Photo]>
    ) -> ListenerRegistration {
        PhotoRepository.listen(in: albumID, onChange: onChange)
    }

    static func fetchPhotos(in albumID: String, completion: @escaping Completion<[Photo]>) {
        PhotoRepository.fetch(in: albumID, completion: completion)
    }

}
