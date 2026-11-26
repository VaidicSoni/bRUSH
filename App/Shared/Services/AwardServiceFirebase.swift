import Foundation
import FirebaseAuth
import FirebaseFirestore

enum AwardType: String {
    case gold
    case silver
    case bronze
}

struct AwardCounts {
    let gold: Int
    let silver: Int
    let bronze: Int
}

struct AwardDetails {
    let counts: AwardCounts
    let didGiveGold: Bool
    let didGiveSilver: Bool
    let didGiveBronze: Bool
}

final class AwardServiceFirebase {
    
    static let shared = AwardServiceFirebase()
    private let db = Firestore.firestore()
    
    private init() {}
    
    private func todayKey() -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "America/Chicago") // CST/CDT
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: Date())
    }
    
    func setAward(_ type: AwardType, forPostOwner userId: String) async throws {
        guard let giverUid = Auth.auth().currentUser?.uid else { return }
        guard giverUid != userId else { return }  // no self awards

        let awardRef = db.collection("dailyFeed")
            .document(userId)
            .collection("awards")
            .document(giverUid)

        let dateKey = todayKey()
        let usageRef = db.collection("awardUsage")
            .document("\(giverUid)_\(dateKey)")
        
        // dont care about return value
     _ = try await db.runTransaction { transaction, errorPointer in

            let usageSnapshot = try? transaction.getDocument(usageRef)

            var goldUsed   = usageSnapshot?.get("goldUsed") as? Bool ?? false
            var silverUsed = usageSnapshot?.get("silverUsed") as? Bool ?? false
            var bronzeUsed = usageSnapshot?.get("bronzeUsed") as? Bool ?? false

            // stop if already used today
            switch type {
            case .gold where goldUsed: return nil
            case .silver where silverUsed: return nil
            case .bronze where bronzeUsed: return nil
            default: break
            }

            // mark usage
            switch type {
            case .gold:   goldUsed = true
            case .silver: silverUsed = true
            case .bronze: bronzeUsed = true
            }

            transaction.setData([
                "giverUid": giverUid,
                "date": dateKey,
                "goldUsed": goldUsed,
                "silverUsed": silverUsed,
                "bronzeUsed": bronzeUsed
            ], forDocument: usageRef, merge: true)

            // Each giver has one active medal per post.
            transaction.setData([
                "giverUid": giverUid,
                "gold": type == .gold,
                "silver": type == .silver,
                "bronze": type == .bronze,
                "updatedAt": FieldValue.serverTimestamp()
            ], forDocument: awardRef, merge: true)

            return nil
        }
    }

    // Updated to return details about what the current user gave
    func fetchAwardDetails(forPostOwner userId: String) async throws -> AwardDetails {
        let snapshot = try await db.collection("dailyFeed")
                .document(userId)
                .collection("awards")
                .getDocuments()

        let today = todayKey()
        let currentUid = Auth.auth().currentUser?.uid
        
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "America/Chicago")
        formatter.dateFormat = "yyyyMMdd"
        
        var gold = 0
        var silver = 0
        var bronze = 0
        
        var myGold = false
        var mySilver = false
        var myBronze = false

        for doc in snapshot.documents {
            // only consider docs that have updatedAt timestamp
            guard let ts = doc.get("updatedAt") as? Timestamp else { continue }
            
            let docDate = formatter.string(from: ts.dateValue())
            // skip medals from previous days
            guard docDate == today else { continue }
            
            let isGold = doc.get("gold") as? Bool ?? false
            let isSilver = doc.get("silver") as? Bool ?? false
            let isBronze = doc.get("bronze") as? Bool ?? false
            
            if isGold { gold += 1 }
            if isSilver { silver += 1 }
            if isBronze { bronze += 1 }
            
            // Check if this award was given by the current user
            // The document ID is the giverUid
            if doc.documentID == currentUid {
                myGold = isGold
                mySilver = isSilver
                myBronze = isBronze
            }
        }
        
        let counts = AwardCounts(gold: gold, silver: silver, bronze: bronze)
        return AwardDetails(counts: counts, didGiveGold: myGold, didGiveSilver: mySilver, didGiveBronze: myBronze)
    }
    
    // Kept for backward compatibility if needed, but delegates to details
    func fetchAwardCounts(forPostOwner userId: String) async throws -> AwardCounts {
        let details = try await fetchAwardDetails(forPostOwner: userId)
        return details.counts
    }
    
    func fetchTodayUsage() async -> (gold: Bool, silver: Bool, bronze: Bool) {
        guard let uid = Auth.auth().currentUser?.uid else { return (false,false,false) }

        let key = todayKey()
        let usageRef = db.collection("awardUsage").document("\(uid)_\(key)")

        do {
            let snap = try await usageRef.getDocument()
            return (
                gold: snap.get("goldUsed") as? Bool ?? false,
                silver: snap.get("silverUsed") as? Bool ?? false,
                bronze: snap.get("bronzeUsed") as? Bool ?? false
            )
        } catch {
            print("No usage doc for today (this is normal on first launch)")
            return (false,false,false)
        }
    }

    
    // update profile counts after awarding
    func incrementUserMedalStats(ownerId: String, giverId: String, type: AwardType) async throws {
        let ownerRef = db.collection("users").document(ownerId)
        let giverRef = db.collection("users").document(giverId)

        var ownerInc: [String: Any] = [:]
        var giverInc: [String: Any] = [:]

        switch type {
        case .gold:
            ownerInc["goldMedalsAccumulated"] = FieldValue.increment(Int64(1))
            giverInc["goldMedalsAwarded"] = FieldValue.increment(Int64(1))
        case .silver:
            ownerInc["silverMedalsAccumulated"] = FieldValue.increment(Int64(1))
            giverInc["silverMedalsAwarded"] = FieldValue.increment(Int64(1))
        case .bronze:
            ownerInc["bronzeMedalsAccumulated"] = FieldValue.increment(Int64(1))
            giverInc["bronzeMedalsAwarded"] = FieldValue.increment(Int64(1))
        }

        try await ownerRef.updateData(ownerInc)
        try await giverRef.updateData(giverInc)
    }
    
}
