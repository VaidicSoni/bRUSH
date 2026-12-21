import DeclaredAgeRange
import Observation

/// Requires a shared age range of 13 or older before the app can open.
@MainActor
@Observable
final class AgeGate {
    enum Status {
        case pending
        case checking
        case allowed
        case blocked
        case unverified
    }

    private(set) var status: Status = .pending
    private static let minimumAge = 13

    func verify(using request: (Int) async throws -> AgeRangeService.Response) async {
        guard status == .pending || status == .unverified else { return }
        status = .checking

        do {
            let response = try await request(Self.minimumAge)
            try Task.checkCancellation()
            switch response {
            case .sharing(let range):
                status = Self.status(forLowerBound: range.lowerBound, upperBound: range.upperBound)
            case .declinedSharing:
                status = .unverified
            @unknown default:
                status = .unverified
            }
        } catch {
            status = .unverified
        }
    }

    #if DEBUG
    /// Lets Debug Simulator builds skip the check. See `RootView`.
    func allowForDevelopment() {
        status = .allowed
    }
    #endif

    static func status(forLowerBound lowerBound: Int?, upperBound: Int?) -> Status {
        if let upperBound, upperBound < minimumAge {
            return .blocked
        }
        // Regional age ranges can differ from the requested threshold.
        if let lowerBound, lowerBound >= minimumAge {
            return .allowed
        }
        return .unverified
    }
}
