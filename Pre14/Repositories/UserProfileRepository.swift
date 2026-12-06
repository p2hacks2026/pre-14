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

        // 未入力の項目は null で保存する（merge: true なので、消した項目も反映される）
        let data: [String: Any] = [
            "name": profile.name,
            "iconURL": profile.iconURL ?? NSNull(),
            "userID": profile.userID ?? NSNull(),
            "location": profile.location ?? NSNull(),
            "zodiac": profile.zodiac ?? NSNull(),
            "mbti": profile.mbti ?? NSNull(),
            "bio": profile.bio ?? NSNull(),
        ]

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
