import FirebaseFirestore
import Foundation

enum UserProfileRepository {
    static func save(
        _ profile: UserProfile,
        completion: @escaping FirestoreRepository.Completion<Void>
    ) {
        guard Firebase.auth.currentUser?.uid == profile.id else {
            completion(.failure(FirestoreRepositoryError.notCurrentUser))
            return
        }

        var data: [String: Any] = ["name": profile.name]
        if let iconURL = profile.iconURL {
            data["iconURL"] = iconURL
        } else {
            data["iconURL"] = NSNull()
        }

        Firebase.db.collection("users").document(profile.id)
            .setData(data, merge: true) { error in
                if let error {
                    completion(.failure(error))
                } else {
                    completion(.success(()))
                }
            }
    }
}
