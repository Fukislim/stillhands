import Foundation

public struct AttemptPacer: Sendable {
    public static let gap: TimeInterval = 12
    public static let maxAttempts = 20

    private var attempts = 0
    private var lastStart: Date?

    public init() {}

    public mutating func mayStart(at now: Date) -> Bool {
        guard attempts < Self.maxAttempts, lastStart.map({ now.timeIntervalSince($0) >= Self.gap }) ?? true else { return false }
        attempts += 1
        lastStart = now
        return true
    }
}
