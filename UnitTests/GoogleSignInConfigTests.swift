import Testing
import Foundation
import FirebaseCore
@testable import brush

/// GoogleSignIn throws an uncaught exception (crashing the app the moment the user taps
/// "Sign in with Google") when the app's URL schemes don't include the OAuth client's
/// reversed client ID. This regressed when GoogleService-Info.plist was regenerated for
/// the com.magico.bRUSH bundle but brush-Info.plist kept the old client's scheme.
struct GoogleSignInConfigTests {

    private var googleServiceInfo: [String: Any] {
        guard let url = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"),
              let dict = NSDictionary(contentsOf: url) as? [String: Any] else { return [:] }
        return dict
    }

    private var registeredURLSchemes: [String] {
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        return types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
    }

    @Test func reversedClientIDIsRegisteredAsURLScheme() throws {
        let reversed = try #require(googleServiceInfo["REVERSED_CLIENT_ID"] as? String)
        #expect(registeredURLSchemes.contains(reversed),
                "Info.plist URL schemes \(registeredURLSchemes) must include \(reversed)")
    }

    @Test func googleServiceInfoMatchesAppBundle() throws {
        let bundleID = try #require(googleServiceInfo["BUNDLE_ID"] as? String)
        #expect(bundleID == Bundle.main.bundleIdentifier)
    }

    @Test func firebaseClientIDMatchesReversedScheme() throws {
        let clientID = try #require(FirebaseApp.app()?.options.clientID)
        let reversed = clientID.split(separator: ".").reversed().joined(separator: ".")
        #expect(registeredURLSchemes.contains(reversed))
    }
}
