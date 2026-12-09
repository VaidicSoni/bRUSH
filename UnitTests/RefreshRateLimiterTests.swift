import Testing
import Foundation
@testable import brush

struct RefreshRateLimiterTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)

    @Test func allowsThreeRefreshesPerMinuteThenLimits() {
        var limiter = RefreshRateLimiter(limit: 3, per: 60)
        #expect(limiter.attempt(at: t0) == .allowed)
        #expect(limiter.attempt(at: t0.addingTimeInterval(5)) == .allowed)
        #expect(limiter.attempt(at: t0.addingTimeInterval(10)) == .allowed)
        #expect(limiter.attempt(at: t0.addingTimeInterval(20)) == .limited(retryAfter: 40))
    }

    @Test func limitedAttemptsAreNotCounted() {
        var limiter = RefreshRateLimiter(limit: 3, per: 60)
        for i in 0..<3 { _ = limiter.attempt(at: t0.addingTimeInterval(Double(i))) }
        for i in 0..<10 { _ = limiter.attempt(at: t0.addingTimeInterval(30 + Double(i))) }
        #expect(limiter.recentRefreshes.count == 3)
        // The first slot frees up exactly one window after the first refresh.
        #expect(limiter.attempt(at: t0.addingTimeInterval(60)) == .allowed)
    }

    @Test func windowSlides() {
        var limiter = RefreshRateLimiter(limit: 3, per: 60)
        _ = limiter.attempt(at: t0)
        _ = limiter.attempt(at: t0.addingTimeInterval(30))
        _ = limiter.attempt(at: t0.addingTimeInterval(50))
        #expect(limiter.attempt(at: t0.addingTimeInterval(61)) == .allowed)   // t0 expired
        #expect(limiter.attempt(at: t0.addingTimeInterval(62)) == .limited(retryAfter: 28))
    }
}
