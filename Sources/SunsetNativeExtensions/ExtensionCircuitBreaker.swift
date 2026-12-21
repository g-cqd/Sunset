public import Foundation

/// 3-strikes circuit breaker preventing a crashing extension from fork-bombing Sunset.
public struct ExtensionCircuitBreaker: Sendable {
    public let maxCrashes: Int
    public let windowSeconds: TimeInterval
    private var history: [String: [Date]] = [:]
    private var tripped: Set<String> = []

    public init(maxCrashes: Int = 3, windowSeconds: TimeInterval = 30) {
        self.maxCrashes = maxCrashes
        self.windowSeconds = windowSeconds
    }

    /// Records a crash at `now` and returns `true` if the circuit breaker is now tripped.
    @discardableResult
    public mutating func recordCrash(for bundleID: String, at now: Date = Date()) -> Bool {
        var dates = (history[bundleID] ?? []).filter { now.timeIntervalSince($0) <= windowSeconds }
        dates.append(now)
        history[bundleID] = dates
        if ExtensionAuthorizationPolicy.circuitBreakerTrips(
            crashesInWindow: dates.count,
            maxCrashes: min(max(maxCrashes, 1), 100)
        ) == 1 {
            tripped.insert(bundleID)
            return true
        }
        return false
    }

    public func isTripped(for bundleID: String) -> Bool {
        tripped.contains(bundleID)
    }

    /// Clears the tripped state after explicit user confirmation ("Reload").
    public mutating func reset(for bundleID: String) {
        tripped.remove(bundleID)
        history[bundleID] = nil
    }
}
