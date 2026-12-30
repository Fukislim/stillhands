import Foundation
import Testing
@testable import StillhandsCore

@Suite struct FaceAttemptTests {
    typealias Frame = FaceAttempt.Frame

    static let start = Date(timeIntervalSince1970: 0)
    static let threshold: Float = 0.5
    static let owner = Frame.face(similarity: 0.8, openness: 0.3)
    static let ownerBlinking = Frame.face(similarity: 0.1, openness: 0.05)
    static let stranger = Frame.face(similarity: 0.1, openness: 0.3)
    static let narrowStranger = Frame.face(similarity: 0.1, openness: 0.2)

    struct Script {
        var steps: [(Frame, TimeInterval)] = []

        func hold(_ frame: Frame, _ seconds: TimeInterval) -> Script {
            var copy = self
            copy.steps.append((frame, seconds))
            return copy
        }

        func blinks(_ count: Int, gap: TimeInterval = 0.25) -> Script {
            (0..<count).reduce(self) { script, _ in script.hold(owner, gap).hold(ownerBlinking, 0.1) }
        }
    }

    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let script: [(Frame, TimeInterval)]
        let outcomes: [FaceAttempt.Outcome]
        var testDescription: String { name }

        init(_ name: String, _ script: Script, _ outcomes: [FaceAttempt.Outcome]) {
            self.name = name
            self.script = script.steps
            self.outcomes = outcomes
        }
    }

    static func run(_ steps: [(Frame, TimeInterval)]) -> (outcomes: [FaceAttempt.Outcome], attempt: FaceAttempt) {
        var attempt = FaceAttempt(startedAt: start, threshold: threshold)
        var time: TimeInterval = 0
        var outcomes: [FaceAttempt.Outcome] = []
        for (frame, seconds) in steps {
            let end = time + seconds
            while time < end - 1e-9 {
                if let outcome = attempt.add(frame, at: start.addingTimeInterval(time)) { outcomes.append(outcome) }
                time += 1.0 / 30
            }
        }
        return (outcomes, attempt)
    }

    static let cases: [Case] = [
        Case("recognised, then three blinks", Script().hold(owner, 0.5).blinks(3).hold(owner, 0.3), [.recognized, .blinked(1), .blinked(2), .verified]),
        Case("two blinks are not enough", Script().hold(owner, 0.5).blinks(2).hold(owner, 6), [.recognized, .blinked(1), .blinked(2), .ended]),
        Case("three blinks spread over 4 s", Script().hold(owner, 0.5).blinks(1).hold(owner, 1.5).blinks(1).hold(owner, 1.5).blinks(1).hold(owner, 1),
             [.recognized, .blinked(1), .blinked(1), .blinked(1), .ended]),
        Case("three natural blinks within 2.2 s", Script().hold(owner, 0.5).blinks(3, gap: 0.95).hold(owner, 4), [.recognized, .blinked(1), .blinked(2), .blinked(2), .ended]),
        Case("someone else during the challenge", Script().hold(owner, 0.5).hold(stranger, 0.2), [.recognized, .ended]),
        Case("face lost during the challenge", Script().hold(owner, 0.5).hold(.noFace, 1), [.recognized, .ended]),
        Case("a stranger never gets the challenge", Script().hold(stranger, 5), [.ended]),
        Case("no face at all", Script().hold(.noFace, 5), [.ended]),
        Case("a missing face breaks the streak", (0..<60).reduce(Script()) { s, _ in s.hold(owner, 0.06).hold(.noFace, 0.03) }, [.ended]),
        Case("nothing after the end", Script().hold(stranger, 5).hold(owner, 0.5).blinks(3), [.ended]),
        Case("a photo of the owner, then someone else blinking with narrower eyes",
             (0..<3).reduce(Script().hold(owner, 0.2).hold(.noFace, 0.3)) { s, _ in s.hold(narrowStranger, 0.15).hold(ownerBlinking, 0.1) }.hold(narrowStranger, 0.3).hold(owner, 0.1).hold(.noFace, 1),
             [.recognized, .blinked(1), .ended]),
        Case("nothing after verifying", Script().hold(owner, 0.5).blinks(3).hold(owner, 0.1).hold(stranger, 1), [.recognized, .blinked(1), .blinked(2), .verified]),
    ]

    @Test(arguments: cases) func outcomes(_ c: Case) {
        #expect(Self.run(c.script).outcomes == c.outcomes)
    }

    @Test func closedEyesAreExemptFromTheIdentityCheck() {
        let script = Script().hold(Self.owner, 0.5).blinks(3).hold(Self.owner, 0.3)
        #expect(script.steps.contains { $0.0 == Self.ownerBlinking })
        #expect(Self.run(script.steps).attempt.phase == .verified)
    }

    @Test func endsWithoutFramesOnceTimeRunsOut() {
        var attempt = FaceAttempt(startedAt: Self.start, threshold: Self.threshold)
        #expect(attempt.expire(at: Self.start.addingTimeInterval(3.9)) == nil)
        #expect(attempt.expire(at: Self.start.addingTimeInterval(FaceAttempt.lookingTimeout)) == .ended)
        #expect(attempt.expire(at: Self.start.addingTimeInterval(10)) == nil)
    }

    @Test func challengeEndsWithoutFrames() {
        var (_, attempt) = Self.run(Script().hold(Self.owner, 0.2).steps)
        #expect(attempt.phase == .challenge)
        #expect(attempt.expire(at: Self.start.addingTimeInterval(0.6)) == nil)
        #expect(attempt.expire(at: Self.start.addingTimeInterval(1)) == .ended)
    }
}
