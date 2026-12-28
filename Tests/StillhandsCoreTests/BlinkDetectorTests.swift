import Foundation
import Testing
@testable import StillhandsCore

@Suite struct BlinkDetectorTests {
    static let start = Date(timeIntervalSince1970: 0)
    static let frame: TimeInterval = 1.0 / 30

    static func run(_ steps: [(openness: Float, seconds: TimeInterval)]) -> [BlinkDetector.Blink] {
        var detector = BlinkDetector()
        var time: TimeInterval = 0
        var blinks: [BlinkDetector.Blink] = []
        for step in steps {
            let end = time + step.seconds
            while time < end - 1e-9 {
                if let blink = detector.add(step.openness, at: start.addingTimeInterval(time)).blink { blinks.append(blink) }
                time += frame
            }
        }
        return blinks
    }

    @Test(arguments: [
        (0.1, 1),
        (0.3, 1),
        (0.5, 1),
        (frame, 0),
        (1.0, 0),
    ] as [(TimeInterval, Int)])
    func countsBlinksByLength(closedFor seconds: TimeInterval, expected: Int) {
        #expect(Self.run([(0.3, 0.5), (0.05, seconds), (0.3, 0.5)]).count == expected)
    }

    @Test func halfClosedEyesAreNotABlink() {
        #expect(Self.run([(0.3, 0.5), (0.2, 0.2), (0.3, 0.5)]).isEmpty)
    }

    @Test func blinkSpansFirstClosedToFirstOpenFrame() throws {
        let blink = try #require(Self.run([(0.3, 0.5), (0.05, 0.1), (0.3, 0.5)]).first)
        #expect(abs(blink.start.timeIntervalSince(Self.start) - 0.5) < 0.01)
        #expect(abs(blink.end.timeIntervalSince(blink.start) - 0.1) < 0.01)
    }

    @Test func countsEveryBlinkInARow() {
        let blink: [(Float, TimeInterval)] = [(0.3, 0.25), (0.05, 0.1)]
        #expect(Self.run(blink + blink + blink + [(0.3, 0.3)]).count == 3)
    }

    @Test func separatesQuickBlinksWhenEyesOnlyPartlyReopen() {
        let quick: [(Float, TimeInterval)] = [(0.15, 0.15), (0.22, 0.07)]
        #expect(Self.run([(0.35, 0.5)] + quick + quick + quick + [(0.35, 0.3)]).count == 3)
    }

    @Test func jitterWhileClosedIsOneBlink() {
        #expect(Self.run([(0.35, 0.5), (0.13, 0.1), (0.16, 0.1), (0.13, 0.1), (0.35, 0.3)]).count == 1)
    }

    @Test func remembersOpenEyesThroughASlowSeries() {
        let slow: [(Float, TimeInterval)] = [(0.16, 0.2), (0.28, 0.35)]
        #expect(Self.run([(0.35, 0.5)] + slow + slow + slow + [(0.35, 0.3)]).count == 3)
    }

    @Test(arguments: [
        (0.3, BlinkDetector.Eyes.open),
        (0.2, .partly),
        (0.1, .closed),
    ] as [(Float, BlinkDetector.Eyes)])
    func classifiesAgainstTheRecentMaximum(_ openness: Float, _ eyes: BlinkDetector.Eyes) {
        var detector = BlinkDetector()
        _ = detector.add(0.3, at: Self.start)
        #expect(detector.add(openness, at: Self.start.addingTimeInterval(0.5)).eyes == eyes)
    }

    @Test func baselineForgetsOldFrames() {
        var detector = BlinkDetector()
        _ = detector.add(0.6, at: Self.start)
        #expect(detector.add(0.3, at: Self.start.addingTimeInterval(2.5)).eyes == .open)
    }
}
