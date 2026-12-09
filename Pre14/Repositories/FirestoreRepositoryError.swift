import Foundation

enum FirestoreRepositoryError: LocalizedError {
    case authenticationRequired
    case notCurrentUser
    case invalidPublicID
    case publicIDTaken
    case publicIDMappingMismatch
    case invalidMemberPair
    case albumPairMismatch
    case albumNotFound
    case notAlbumMember
    case photoNotFound
    case invalidPhotoBatch
    case emptyPhotoData
    case invalidGoodPoint
    case goodPointAlreadyExists
    case missingTransactionResult

    var errorDescription: String? {
        switch self {
        case .authenticationRequired:
            return "A signed-in user is required for this operation."
        case .notCurrentUser:
            return "The supplied user ID does not match the signed-in user."
        case .invalidPublicID:
            return "ユーザーIDは5〜20文字の英数字、ピリオド、アンダースコア、ハイフンで入力してください。"
        case .publicIDTaken:
            return "このユーザーIDは既に使われています。"
        case .publicIDMappingMismatch:
            return "ユーザーIDの登録情報に不整合があります。"
        case .invalidMemberPair:
            return "An album requires two different, non-empty user IDs."
        case .albumPairMismatch:
            return "The album ID is already associated with a different member pair."
        case .albumNotFound:
            return "The album does not exist or has invalid member data."
        case .notAlbumMember:
            return "Only an album member can post photos or comments."
        case .photoNotFound:
            return "The photo does not exist in the specified album."
        case .invalidPhotoBatch:
            return "A photo submission must contain between 1 and 499 photos."
        case .emptyPhotoData:
            return "A photo submission contains empty image data."
        case .invalidGoodPoint:
            return "いいところは1〜12文字で入力してください。"
        case .goodPointAlreadyExists:
            return "この写真へのいいところは既に書かれています。"
        case .missingTransactionResult:
            return "The Firestore transaction completed without returning its result."
        }
    }
}
