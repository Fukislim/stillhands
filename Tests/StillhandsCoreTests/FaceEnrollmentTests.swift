import Foundation
import Testing
@testable import StillhandsCore

@Suite struct FaceEnrollmentTests {
    static let start = Date(timeIntervalSince1970: 0)

    @Test func collectsSpacedSamples() throws {
        var enrollment = FaceEnrollment(startedAt: Self.start)
        let offsets: [TimeInterval] = [0, 0.1, 0.35, 0.5, 0.7, 1.05, 1.4]
        let results = offsets.map { enrollment.add([Float($0), 1], at: Self.start.addingTimeInterval($0)) }
        let templates = results.compactMap { $0 }
        #expect(results.dropLast().allSatisfy { $0 == nil })
        #expect(templates.count == 1)
        let template = try #require(templates.first)
        #expect(template.embeddings == [0, 0.35, 0.7, 1.05, 1.4].map { [Float($0), 1] })
        #expect(template.modelID == FaceTemplate.currentModelID)
    }

    @Test func reportsProgress() {
        var enrollment = FaceEnrollment(startedAt: Self.start)
        #expect(enrollment.progress == 0)
        _ = enrollment.add([1], at: Self.start)
        _ = enrollment.add([1], at: Self.start.addingTimeInterval(1))
        #expect(enrollment.progress == 0.4)
    }

    @Test func expires() {
        let enrollment = FaceEnrollment(startedAt: Self.start)
        #expect(!enrollment.hasExpired(at: Self.start.addingTimeInterval(FaceEnrollment.timeout - 0.1)))
        #expect(enrollment.hasExpired(at: Self.start.addingTimeInterval(FaceEnrollment.timeout)))
    }
}
