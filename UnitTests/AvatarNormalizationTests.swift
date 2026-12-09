import Testing
import UIKit
@testable import brush

/// Profiles created before human avatars existed must still render their fun avatar.
struct AvatarNormalizationTests {

    @Test func legacyFunProfileIsMappedToRenamedFunAssets() throws {
        let legacy: [String: Any] = [
            "avatarBackground": "background_4",
            "avatarFace": "face_3",
            "avatarEyes": "eyes_2",
            "avatarMouth": "mouth_4",
            "avatarHair": "hair_2"
        ]
        let profile = try UserService.shared.mapDataToProfile(data: legacy, uid: "legacy")

        #expect(profile.avatarType == "fun")
        #expect(profile.avatarBackground == "background_4")
        #expect(profile.avatarBody == "fun_face_3")
        #expect(profile.avatarEyes == "fun_eyes_2")
        #expect(profile.avatarMouth == "fun_mouth_4")
        #expect(profile.avatarHair == "fun_hair_2")

        for asset in [profile.avatarBody, profile.avatarEyes, profile.avatarMouth, profile.avatarHair] {
            #expect(UIImage(named: asset!) != nil, "missing artwork for \(asset!)")
        }
    }

    @Test func currentFunProfileIsUntouched() {
        let fields = StoredAvatarFields(firestore: [
            "avatarType": "fun", "avatarBackground": "background_9", "avatarBody": "fun_face_12",
            "avatarEyes": "fun_eyes_5", "avatarMouth": "fun_mouth_1", "avatarHair": "fun_hair_6"
        ])
        #expect(fields == StoredAvatarFields(avatarType: "fun", background: "background_9", body: "fun_face_12",
                                             face: nil, eyes: "fun_eyes_5", mouth: "fun_mouth_1", hair: "fun_hair_6"))
        #expect(fields.body == "fun_face_12")
        #expect(fields.eyes == "fun_eyes_5")
    }

    @Test func personalProfileKeepsHumanAssetNames() {
        let fields = StoredAvatarFields(firestore: [
            "avatarType": "personal", "avatarBody": "body_2", "avatarEyes": "eyes_2",
            "avatarMouth": "mouth_4", "avatarHair": "hair_2", "avatarFace": "face_1"
        ])
        #expect(fields.avatarType == "personal")
        #expect(fields.body == "body_2")
        #expect(fields.eyes == "eyes_2")
        #expect(fields.hair == "hair_2")
    }

    @Test func personalProfileWithRemovedBodyIsNotMistakenForLegacy() {
        let fields = StoredAvatarFields(firestore: [
            "avatarType": "personal", "avatarFace": "face_1", "avatarEyes": "eyes_3"
        ])
        #expect(fields.avatarType == "personal")
        #expect(fields.body == nil)
        #expect(fields.eyes == "eyes_3")
    }

    @Test func emptyProfileDefaultsToPersonal() {
        let fields = StoredAvatarFields(firestore: [:])
        #expect(fields.avatarType == "personal")
        #expect(fields.body == nil)
    }

    @Test func funEyePickerOnlyOffersExistingArtwork() {
        #expect(!AvatarOptions.funEyes.isEmpty)
        for name in AvatarOptions.funEyes {
            #expect(UIImage(named: name) != nil, "\(name) has no artwork")
        }
    }
}
