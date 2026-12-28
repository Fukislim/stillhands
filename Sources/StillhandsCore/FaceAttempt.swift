import Foundation

public struct FaceAttempt: Sendable {
    public static let lookingTimeout: TimeInterval = 4
    public static let matchesToRecognize = 3
    public static let challengeTimeout: TimeInterval = 5
    public static let blinksNeeded = 3
    public static let blinkWindow: TimeInterval = 1.5
    public static let mismatchesToEnd = 3
    public static let faceLostLimit: TimeInterval = 0.7

    public enum Frame: Equatable, Sendable {
        case noFace
        case face(similarity: Float, openness: Float)
    }

    public enum Phase: Equatable, Sendable { case looking, challenge, verified, ended }
    public enum Outcome: Equatable, Sendable { case recognized, verified, ended }

    public private(set) var phase = Phase.looking
    private let startedAt: Date
    private let threshold: Float
    private var challengeStartedAt = Date.distantFuture
    private var lastFaceAt: Date?
    private var matches = 0
    private var mismatches = 0
    private var detector = BlinkDetector()
    private var blinks: [BlinkDetector.Blink] = []

    public init(startedAt: Date, threshold: Float) {
        self.startedAt = startedAt
        self.threshold = threshold
    }

    public mutating func add(_ frame: Frame, at time: Date) -> Outcome? {
        if let outcome = expire(at: time) { return outcome }
        guard case let .face(similarity, openness) = frame else {
            matches = 0
            return nil
        }
        lastFaceAt = time
        let (eyes, blink) = detector.add(openness, at: time)
        let matched = similarity >= threshold

        switch phase {
        case .looking:
            matches = matched ? matches + 1 : 0
            guard matches >= Self.matchesToRecognize else { return nil }
            phase = .challenge
            challengeStartedAt = time
            return .recognized
        case .challenge:
            if eyes == .open {
                mismatches = matched ? 0 : mismatches + 1
                if mismatches >= Self.mismatchesToEnd { return end() }
            }
            if let blink, blink.start >= challengeStartedAt { blinks.append(blink) }
            guard Self.isGesture(blinks) else { return nil }
            phase = .verified
            return .verified
        case .verified, .ended:
            return nil
        }
    }

    public mutating func expire(at time: Date) -> Outcome? {
        switch phase {
        case .looking where time.timeIntervalSince(startedAt) >= Self.lookingTimeout:
            return end()
        case .challenge where time.timeIntervalSince(challengeStartedAt) >= Self.challengeTimeout:
            return end()
        case .challenge where lastFaceAt.map { time.timeIntervalSince($0) >= Self.faceLostLimit } ?? true:
            return end()
        default:
            return nil
        }
    }

    public static func isGesture(_ blinks: [BlinkDetector.Blink]) -> Bool {
        guard let last = blinks.last, let first = blinks.suffix(blinksNeeded).first, blinks.count >= blinksNeeded else { return false }
        return last.end.timeIntervalSince(first.start) <= blinkWindow
    }

    private mutating func end() -> Outcome {
        phase = .ended
        return .ended
    }
}
