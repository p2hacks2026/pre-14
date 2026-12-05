import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

/// Firebaseの各サービスへの入口。SDKが3つともリンクされていることの確認も兼ねる。
enum Firebase {
    static var auth: Auth { Auth.auth() }
    static var db: Firestore { Firestore.firestore() }
    static var storage: Storage { Storage.storage() }
}
