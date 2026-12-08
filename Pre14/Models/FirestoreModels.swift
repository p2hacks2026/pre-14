import FirebaseFirestore
import Foundation

struct UserProfile: Identifiable {
    let id: String
    let name: String
    let iconURL: String?
    let publicID: String?
    let zodiacSign: String?
    let mbti: String?
    let location: String?
    let bio: String?

    init(
        id: String,
        name: String,
        iconURL: String? = nil,
        publicID: String? = nil,
        zodiacSign: String? = nil,
        mbti: String? = nil,
        location: String? = nil,
        bio: String? = nil
    ) {
        self.id = id
        self.name = name
        self.iconURL = iconURL
        self.publicID = publicID
        self.zodiacSign = zodiacSign
        self.mbti = mbti
        self.location = location
        self.bio = bio
    }

    init(document: DocumentSnapshot) throws {
        let data = try FirestoreDocumentDecoder.data(from: document)
        guard let name = data["name"] as? String else {
            throw FirestoreModelError.invalidField("name", documentPath: document.reference.path)
        }

        self.id = document.documentID
        self.name = name
        self.iconURL = try FirestoreDocumentDecoder.optionalString(
            "iconURL",
            in: data,
            documentPath: document.reference.path
        )
        self.publicID = try FirestoreDocumentDecoder.optionalString(
            "publicID",
            in: data,
            documentPath: document.reference.path
        )
        self.zodiacSign = try FirestoreDocumentDecoder.optionalString(
            "zodiacSign",
            in: data,
            documentPath: document.reference.path
        )
        self.mbti = try FirestoreDocumentDecoder.optionalString(
            "mbti",
            in: data,
            documentPath: document.reference.path
        )
        self.location = try FirestoreDocumentDecoder.optionalString(
            "location",
            in: data,
            documentPath: document.reference.path
        )
        self.bio = try FirestoreDocumentDecoder.optionalString(
            "bio",
            in: data,
            documentPath: document.reference.path
        )
    }
}

enum PublicIDPolicy {
    static func isValid(_ value: String) -> Bool {
        guard value.range(of: "^[A-Za-z0-9._-]{5,20}$", options: .regularExpression) != nil else {
            return false
        }
        return !(value.hasPrefix("__") && value.hasSuffix("__"))
    }
}

struct Album: Identifiable {
    let id: String
    let memberUIDs: [String]
    let metAt: Date
    let firstPhotoID: String?
    let lastUpdatedAt: Date?

    init(document: DocumentSnapshot) throws {
        let data = try FirestoreDocumentDecoder.data(from: document)
        guard let memberUIDs = data["memberUIDs"] as? [String],
              memberUIDs.count == 2,
              Set(memberUIDs).count == 2 else {
            throw FirestoreModelError.invalidField("memberUIDs", documentPath: document.reference.path)
        }
        guard let metAt = (data["metAt"] as? Timestamp)?.dateValue() else {
            throw FirestoreModelError.invalidField("metAt", documentPath: document.reference.path)
        }

        self.id = document.documentID
        self.memberUIDs = memberUIDs
        self.metAt = metAt
        self.firstPhotoID = try FirestoreDocumentDecoder.optionalString(
            "firstPhotoID",
            in: data,
            documentPath: document.reference.path
        )
        self.lastUpdatedAt = try FirestoreDocumentDecoder.optionalDate(
            "lastUpdatedAt",
            in: data,
            documentPath: document.reference.path
        )
    }
}

struct Photo: Identifiable {
    let id: String
    let imagePath: String
    let capturedAt: Date
    let postedAt: Date
    let postedByUID: String
    let isFirstMeeting: Bool
    /// いいところを見つけられた人（写っている人）。古い写真には無い。
    let subjectUID: String?
    /// 「いいところ」のひと言。古い写真には無い。
    let caption: String?

    init(document: DocumentSnapshot) throws {
        let data = try FirestoreDocumentDecoder.data(from: document)
        guard let imagePath = data["imagePath"] as? String else {
            throw FirestoreModelError.invalidField("imagePath", documentPath: document.reference.path)
        }
        guard let capturedAt = (data["capturedAt"] as? Timestamp)?.dateValue() else {
            throw FirestoreModelError.invalidField("capturedAt", documentPath: document.reference.path)
        }
        guard let postedAt = (data["postedAt"] as? Timestamp)?.dateValue() else {
            throw FirestoreModelError.invalidField("postedAt", documentPath: document.reference.path)
        }
        guard let postedByUID = data["postedByUID"] as? String else {
            throw FirestoreModelError.invalidField("postedByUID", documentPath: document.reference.path)
        }
        guard let isFirstMeeting = data["isFirstMeeting"] as? Bool else {
            throw FirestoreModelError.invalidField("isFirstMeeting", documentPath: document.reference.path)
        }

        self.id = document.documentID
        self.imagePath = imagePath
        self.capturedAt = capturedAt
        self.postedAt = postedAt
        self.postedByUID = postedByUID
        self.isFirstMeeting = isFirstMeeting
        self.subjectUID = try FirestoreDocumentDecoder.optionalString(
            "subjectUID", in: data, documentPath: document.reference.path
        )
        self.caption = try FirestoreDocumentDecoder.optionalString(
            "caption", in: data, documentPath: document.reference.path
        )
    }
}

struct PhotoComment: Identifiable {
    let id: String
    let postedByUID: String
    let text: String
    let postedAt: Date

    init(document: DocumentSnapshot) throws {
        let data = try FirestoreDocumentDecoder.data(from: document)
        guard let postedByUID = data["postedByUID"] as? String else {
            throw FirestoreModelError.invalidField("postedByUID", documentPath: document.reference.path)
        }
        guard let text = data["text"] as? String else {
            throw FirestoreModelError.invalidField("text", documentPath: document.reference.path)
        }
        guard let postedAt = (data["postedAt"] as? Timestamp)?.dateValue() else {
            throw FirestoreModelError.invalidField("postedAt", documentPath: document.reference.path)
        }

        self.id = document.documentID
        self.postedByUID = postedByUID
        self.text = text
        self.postedAt = postedAt
    }
}

struct PhotoUploadInput {
    let jpegData: Data
    let capturedAt: Date
    /// いいところを見つけられた人（写っている人）のUID。
    var subjectUID: String? = nil
    /// 「いいところ」のひと言。
    var caption: String? = nil
    /// 端末内で付けた写真のID。指定すると、Firestore／StorageのIDにもそのまま使う（投稿の前後でIDが変わらない）。
    var id: String? = nil
}

struct PhotoSubmissionReceipt {
    let photoID: String
    let imagePath: String
    let isFirstMeeting: Bool
}

private enum FirestoreModelError: LocalizedError {
    case missingDocument(String)
    case invalidField(String, documentPath: String)

    var errorDescription: String? {
        switch self {
        case .missingDocument(let path):
            return "Firestore document has no data: \(path)"
        case .invalidField(let field, let path):
            return "Invalid or missing field '\(field)' in Firestore document: \(path)"
        }
    }
}

private enum FirestoreDocumentDecoder {
    static func data(from document: DocumentSnapshot) throws -> [String: Any] {
        guard let data = document.data() else {
            throw FirestoreModelError.missingDocument(document.reference.path)
        }
        return data
    }

    static func optionalString(
        _ field: String,
        in data: [String: Any],
        documentPath: String
    ) throws -> String? {
        guard let value = data[field], !(value is NSNull) else { return nil }
        guard let string = value as? String else {
            throw FirestoreModelError.invalidField(field, documentPath: documentPath)
        }
        return string
    }

    static func optionalDate(
        _ field: String,
        in data: [String: Any],
        documentPath: String
    ) throws -> Date? {
        guard let value = data[field], !(value is NSNull) else { return nil }
        guard let timestamp = value as? Timestamp else {
            throw FirestoreModelError.invalidField(field, documentPath: documentPath)
        }
        return timestamp.dateValue()
    }
}
