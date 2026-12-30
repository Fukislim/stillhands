import Foundation
import Testing
@testable import StillhandsCore

struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@Suite struct RandomInputTests {
    @Test(arguments: 0..<100 as Range<UInt64>)
    func aLockedCategoryNeverPasses(seed: UInt64) {
        var random = SeededGenerator(state: seed)
        var policy = EventPolicy(shortcut: .random(using: &random))
        policy.isLocked = true
        policy.active = Set(InputCategory.allCases)
        policy.isRecording = .random(using: &random)
        let decisions = (0..<200).map { step in
            let code = KeyNames.randomPool.randomElement(using: &random)!
            let events: [EventKind] = [
                .keyDown(keyCode: code, flags: random.next(), autorepeat: .random(using: &random)),
                .keyUp(keyCode: code), .modifiers(flags: random.next()), .systemDefined(subtype: EventPolicy.mediaKeySubtype), .pointerMove, .click, .scroll, .gesture,
            ]
            return policy.decide(events.randomElement(using: &random)!, at: TimeInterval(step))
        }
        #expect(!decisions.contains(.pass))
    }

    @Test(arguments: 0..<200 as Range<UInt64>)
    func aFaceThatStopsMatchingNeverUnlocks(seed: UInt64) {
        var random = SeededGenerator(state: seed)
        var attempt = FaceAttempt(startedAt: Date(timeIntervalSince1970: 0), threshold: 0.42)
        let strangerOpenness = Float.random(in: 0.1...0.4, using: &random)
        var eyesClosed = false
        for step in 0..<180 {
            let time = Date(timeIntervalSince1970: Double(step) / 30)
            if step % Int.random(in: 3...6, using: &random) == 0 { eyesClosed.toggle() }
            let recognized = attempt.phase != .looking
            let frame = recognized
                ? FaceAttempt.Frame.face(similarity: .random(in: -0.2...0.41, using: &random), openness: eyesClosed ? 0.03 : strangerOpenness)
                : .face(similarity: 0.8, openness: 0.35)
            _ = attempt.add(frame, at: time)
        }
        #expect(attempt.phase != .verified)
    }
}
