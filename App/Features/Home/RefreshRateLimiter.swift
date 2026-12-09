import Foundation

/// Sliding-window limiter for user-initiated refreshes, so repeated pull-to-refresh
/// can't fan out into a burst of Firestore reads.
struct RefreshRateLimiter {
    enum Decision: Equatable {
        case allowed
        case limited(retryAfter: TimeInterval)
    }

    let limit: Int
    let window: TimeInterval
    private(set) var recentRefreshes: [Date] = []

    init(limit: Int = 3, per window: TimeInterval = 60) {
        self.limit = limit
        self.window = window
    }

    /// Records a refresh if one is allowed right now; otherwise reports how long to wait.
    mutating func attempt(at now: Date = Date()) -> Decision {
        recentRefreshes.removeAll { now.timeIntervalSince($0) >= window }
        guard recentRefreshes.count < limit else {
            let oldest = recentRefreshes.first ?? now
            return .limited(retryAfter: max(0, window - now.timeIntervalSince(oldest)))
        }
        recentRefreshes.append(now)
        return .allowed
    }
}
