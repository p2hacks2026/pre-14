import FirebaseStorage
import Foundation

struct PhotoUploadTask {
    let id: String
    let input: PhotoUploadInput
    let imagePath: String

    var storageReference: StorageReference {
        Firebase.storage.reference(withPath: imagePath)
    }
}

enum PhotoStorageRepository {
    static func upload(
        _ photos: [PhotoUploadTask],
        completion: @escaping FirestoreRepository.Completion<Void>
    ) {
        upload(photos, at: 0, uploaded: [], completion: completion)
    }

    /// Storageの写真を読み込む（1枚、最大10MB）。
    static func download(
        imagePath: String,
        completion: @escaping FirestoreRepository.Completion<Data>
    ) {
        Firebase.storage.reference(withPath: imagePath).getData(maxSize: 10 * 1024 * 1024) { data, error in
            if let error {
                completion(.failure(error))
            } else if let data {
                completion(.success(data))
            } else {
                completion(.failure(FirestoreRepositoryError.emptyPhotoData))
            }
        }
    }

    static func failAfterCleaning<Value>(
        _ references: [StorageReference],
        originalError: Error,
        completion: @escaping FirestoreRepository.Completion<Value>
    ) {
        cleanup(references, at: 0) { cleanupErrors in
            guard !cleanupErrors.isEmpty else {
                completion(.failure(originalError))
                return
            }
            completion(.failure(PhotoCleanupError(
                submissionError: originalError,
                cleanupErrors: cleanupErrors
            )))
        }
    }

    private static func upload(
        _ photos: [PhotoUploadTask],
        at index: Int,
        uploaded: [StorageReference],
        completion: @escaping FirestoreRepository.Completion<Void>
    ) {
        guard index < photos.count else {
            completion(.success(()))
            return
        }

        let photo = photos[index]
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        photo.storageReference.putData(photo.input.jpegData, metadata: metadata) { _, error in
            if let error {
                failAfterCleaning(uploaded, originalError: error, completion: completion)
                return
            }
            upload(photos, at: index + 1, uploaded: uploaded + [photo.storageReference], completion: completion)
        }
    }

    private static func cleanup(
        _ references: [StorageReference],
        at index: Int,
        cleanupErrors: [Error] = [],
        completion: @escaping ([Error]) -> Void
    ) {
        guard index < references.count else {
            completion(cleanupErrors)
            return
        }

        references[index].delete { error in
            var errors = cleanupErrors
            if let error {
                errors.append(error)
            }
            cleanup(
                references,
                at: index + 1,
                cleanupErrors: errors,
                completion: completion
            )
        }
    }
}

private struct PhotoCleanupError: LocalizedError {
    let submissionError: Error
    let cleanupErrors: [Error]

    var errorDescription: String? {
        let cleanupDescription = cleanupErrors
            .map(\.localizedDescription)
            .joined(separator: "; ")
        return "Photo submission failed: \(submissionError.localizedDescription). "
            + "Storage cleanup also failed: \(cleanupDescription)"
    }
}
