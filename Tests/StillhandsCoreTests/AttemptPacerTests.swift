import Foundation
import Testing
@testable import StillhandsCore

@Suite struct AttemptPacerTests {
    static let start = Date(timeIntervalSince1970: 0)

    @Test func spacesAttempts() {
        var pacer = AttemptPacer()
        let allowed = [0, 5, 11.9, 12, 13, 24].map { pacer.mayStart(at: Self.start.addingTimeInterval($0)) }
        #expect(allowed == [true, false, false, true, false, true])
    }

    @Test func capsAttempts() {
        var pacer = AttemptPacer()
        let allowed = (0..<AttemptPacer.maxAttempts + 5).map { pacer.mayStart(at: Self.start.addingTimeInterval(Double($0) * AttemptPacer.gap)) }
        #expect(allowed.filter { $0 }.count == AttemptPacer.maxAttempts)
        #expect(allowed.suffix(5) == Array(repeating: false, count: 5))
    }
}
