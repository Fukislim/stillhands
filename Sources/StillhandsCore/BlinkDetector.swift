import Foundation

public struct BlinkDetector: Sendable {
    public static let baselineWindow: TimeInterval = 2
    public static let closedRatio: Float = 0.5
    public static let openRatio: Float = 0.75
    public static let reopenRise: Float = 0.15
    public static let shortestBlink: TimeInterval = 0.06
    public static let longestBlink: TimeInterval = 0.6

    public enum Eyes: Equatable, Sendable { case open, partly, closed }

    public struct Blink: Equatable, Sendable {
        public let start: Date
        public let end: Date
    }

    private var recent: [(time: Date, openness: Float)] = []
    private var closed: (since: Date, lowest: Float)?

    public init() {}

    public mutating func add(_ openness: Float, at time: Date) -> (eyes: Eyes, blink: Blink?) {
        recent.removeAll { time.timeIntervalSince($0.time) > Self.baselineWindow }
        recent.append((time, openness))
        let baseline = recent.map(\.openness).max() ?? openness
        let eyes: Eyes = openness < baseline * Self.closedRatio ? .closed : openness > baseline * Self.openRatio ? .open : .partly

        if eyes == .closed {
            closed = (closed?.since ?? time, min(closed?.lowest ?? openness, openness))
            return (eyes, nil)
        }
        guard let (start, lowest) = closed, openness >= lowest + baseline * Self.reopenRise else { return (eyes, nil) }
        closed = nil
        let length = time.timeIntervalSince(start)
        return (eyes, length >= Self.shortestBlink && length <= Self.longestBlink ? Blink(start: start, end: time) : nil)
    }
}
