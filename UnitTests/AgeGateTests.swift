import DeclaredAgeRange
import XCTest
@testable import brush

final class AgeGateTests: XCTestCase {
    @MainActor
    func testSharedRangesAgainstMinimumAge() {
        XCTAssertEqual(AgeGate.status(forLowerBound: nil, upperBound: 12), .blocked)
        XCTAssertEqual(AgeGate.status(forLowerBound: 13, upperBound: 15), .allowed)
        XCTAssertEqual(AgeGate.status(forLowerBound: 18, upperBound: nil), .allowed)
        XCTAssertEqual(AgeGate.status(forLowerBound: 12, upperBound: 14), .unverified)
        XCTAssertEqual(AgeGate.status(forLowerBound: nil, upperBound: nil), .unverified)
    }

    @MainActor
    func testFailedRequestKeepsGateClosedAndAllowsRetry() async {
        let gate = AgeGate()
        XCTAssertEqual(gate.status, .pending)

        await gate.verify { minimumAge in
            XCTAssertEqual(minimumAge, 13)
            XCTAssertEqual(gate.status, .checking)
            throw AgeRangeService.Error.notAvailable
        }
        XCTAssertEqual(gate.status, .unverified)

        await gate.verify { minimumAge in
            XCTAssertEqual(minimumAge, 13)
            XCTAssertEqual(gate.status, .checking)
            return .declinedSharing
        }
        XCTAssertEqual(gate.status, .unverified)
    }
}
