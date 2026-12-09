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
    /// 重複判定に使うキー。大文字小文字を区別しない（`Nao` と `nao` は同じID扱い）。
    /// 画面には、入力したままの `publicID` を表示する。
    static func key(for value: String) -> String { value.lowercased() }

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
    let takenBy: String
    let isFirst: Bool
    let goodPoints: [String: String]

    init(document: DocumentSnapshot) throws {
        let data = try FirestoreDocumentDecoder.data(from: document)
        guard let imagePath = data["imagePath"] as? String else {
            throw FirestoreModelError.invalidField("imagePath", documentPath: document.reference.path)
        }
        guard let capturedAt = (data["capturedAt"] as? Timestamp)?.dateValue() else {
            throw FirestoreModelError.invalidField("capturedAt", documentPath: document.reference.path)
        }
        guard let takenBy = data["takenBy"] as? String else {
            throw FirestoreModelError.invalidField("takenBy", documentPath: document.reference.path)
        }
        guard let isFirst = data["isFirst"] as? Bool else {
            throw FirestoreModelError.invalidField("isFirst", documentPath: document.reference.path)
        }
        let goodPoints = (data["goodPoints"] as? [String: String]) ?? [:]

        self.id = document.documentID
        self.imagePath = imagePath
        self.capturedAt = capturedAt
        self.takenBy = takenBy
        self.isFirst = isFirst
        self.goodPoints = goodPoints
    }
}

struct PhotoUploadInput {
    let jpegData: Data
    let capturedAt: Date
    let goodPoint: String?
}

struct PhotoSubmissionReceipt {
    let photoID: String
    let imagePath: String
    let isFirst: Bool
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
