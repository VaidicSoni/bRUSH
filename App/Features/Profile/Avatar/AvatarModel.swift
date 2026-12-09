import Foundation
import UIKit

enum AvatarType: String, CaseIterable, Codable {
    case fun = "fun"
    case personal = "personal"
    
    var displayName: String {
        switch self {
        case .fun: return "Fun"
        case .personal: return "Personal"
        }
    }
}

struct AvatarParts: Codable, Equatable {
    var avatarType: AvatarType
    var background: String
    var body: String?
    var shirt: String?
    var eyes: String?
    var mouth: String?
    var hair: String?
    var facialHair: String?
    
    // For fun avatars (alien) - these map to the old face/eyes/mouth/hair system
    var face: String? {
        get { body } // Map body to face for fun avatars
        set { body = newValue }
    }
    
    // Default avatar - empty body
    static let `default` = AvatarParts(
        avatarType: .personal,
        background: "background_1",
        body: nil,
        shirt: nil,
        eyes: nil,
        mouth: nil,
        hair: nil
    )
}

// Available avatar options
struct AvatarOptions {
    // Personal avatar options (human)
    static let personalBackgrounds = (1...21).map { "background_\($0)" }
    static let personalBodies = (1...7).map { "body_\($0)" }
    static let personalShirts = (1...16).map { "shirt_\($0)" }
    static let personalEyes = (1...7).map { "eyes_\($0)" }
    static let personalMouths = (1...8).map { "mouth_\($0)" }
    static let personalHairs = (1...56).map { "hair_\($0)" }
    static let personalFacialHairs = (1...10).map { "facial_hair_\($0)" } // Facial Hair

    
    // Fun avatar options (alien) - using actual fun_ prefixed files
    static let funBackgrounds = (1...21).map { "background_\($0)" }
    static let funFaces = (1...16).map { "fun_face_\($0)" }
    // fun_eyes_3 and fun_eyes_7 have no artwork; offering them produced an eyeless avatar.
    static let funEyes = (1...10).map { "fun_eyes_\($0)" }.filter { UIImage(named: $0) != nil }
    static let funMouths = (1...11).map { "fun_mouth_\($0)" }
    static let funHairs = (1...6).map { "fun_hair_\($0)" }
    
    // Legacy support - these will be deprecated
    static let backgrounds = personalBackgrounds
    static let bodies = personalBodies
    static let shirts = personalShirts
    static let eyes = personalEyes
    static let mouths = personalMouths
    static let hairs = personalHairs
}

/// Avatar fields exactly as read from a Firestore user document, normalized for rendering.
///
/// Accounts created before human avatars existed (KAN-145, Oct 2025) stored the then-only
/// "fun" avatar with no `avatarType`, the face in `avatarFace`, and un-prefixed part names
/// (`face_3`, `eyes_2`, ...). Those assets were later renamed with a `fun_` prefix and the
/// un-prefixed `eyes_N`/`mouth_N`/`hair_N` names now belong to the *human* avatar set, so
/// such profiles rendered as an empty background with stray human features.
struct StoredAvatarFields: Equatable {
    var avatarType: String
    var background: String?
    var body: String?
    var eyes: String?
    var mouth: String?
    var hair: String?

    init(avatarType: String?, background: String?, body: String?, face: String?,
         eyes: String?, mouth: String?, hair: String?) {
        // Every current write path sets avatarType, so its absence marks a legacy document.
        let isLegacyFun = avatarType == nil && body == nil && face != nil
        let isFun = isLegacyFun || avatarType == AvatarType.fun.rawValue

        self.avatarType = isFun ? AvatarType.fun.rawValue : (avatarType ?? AvatarType.personal.rawValue)
        self.background = background
        if isFun {
            self.body = Self.funAsset(body ?? face, part: "face")
            self.eyes = Self.funAsset(eyes, part: "eyes")
            self.mouth = Self.funAsset(mouth, part: "mouth")
            self.hair = Self.funAsset(hair, part: "hair")
        } else {
            self.body = body
            self.eyes = eyes
            self.mouth = mouth
            self.hair = hair
        }
    }

    init(firestore data: [String: Any]) {
        self.init(
            avatarType: data["avatarType"] as? String,
            background: data["avatarBackground"] as? String,
            body: data["avatarBody"] as? String,
            face: data["avatarFace"] as? String,
            eyes: data["avatarEyes"] as? String,
            mouth: data["avatarMouth"] as? String,
            hair: data["avatarHair"] as? String
        )
    }

    /// Maps a legacy `<part>_N` name to its renamed `fun_<part>_N` asset.
    private static func funAsset(_ name: String?, part: String) -> String? {
        guard let name else { return nil }
        if name.hasPrefix("\(part)_") { return "fun_\(name)" }
        return name
    }
}
