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
        takenBy: String,
        completion: @escaping Completion<[PhotoSubmissionReceipt]>
    ) {
        PhotoRepository.post(
            photos,
            to: albumID,
            takenBy: takenBy,
            completion: completion
        )
    }

    static func addGoodPoint(
        _ text: String,
        to photoID: String,
        in albumID: String,
        writtenByUID: String,
        completion: @escaping Completion<Void>
    ) {
        PhotoRepository.addGoodPoint(
            text,
            to: photoID,
            in: albumID,
            writtenByUID: writtenByUID,
            completion: completion
        )
    }

    static func fetchAlbums(for uid: String, completion: @escaping Completion<[Album]>) {
        AlbumRepository.fetch(for: uid, completion: completion)
    }

    static func fetchPhotos(in albumID: String, completion: @escaping Completion<[Photo]>) {
        PhotoRepository.fetch(in: albumID, completion: completion)
    }

}
