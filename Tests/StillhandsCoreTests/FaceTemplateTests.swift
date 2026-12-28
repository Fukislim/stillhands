import Foundation
import Testing
@testable import StillhandsCore

@Suite struct FaceTemplateTests {
    @Test(arguments: [
        ([1, 0], [1, 0], 1),
        ([1, 0], [0, 1], 0),
        ([1, 0], [-1, 0], -1),
        ([3, 4], [6, 8], 1),
        ([0, 0], [1, 0], 0),
        ([], [], 0),
        ([1, 0], [1, 0, 0], 0),
    ] as [([Float], [Float], Float)])
    func cosine(_ a: [Float], _ b: [Float], _ expected: Float) {
        #expect(abs(FaceTemplate.cosine(a, b) - expected) < 1e-6)
    }

    @Test func similarityIsTheBestMatch() {
        let template = FaceTemplate(embeddings: [[1, 0], [0, 1]])
        #expect(template.similarity(to: [0, 2]) == 1)
        #expect(abs(template.similarity(to: [1, 1]) - 0.70710677) < 1e-6)
    }

    @Test func emptyTemplateMatchesNothing() {
        #expect(FaceTemplate(embeddings: []).similarity(to: [1, 0]) == 0)
    }

    @Test func roundTripsThroughJSON() throws {
        let template = FaceTemplate(embeddings: [[0.5, -0.25], [1, 2]])
        let decoded = try JSONDecoder().decode(FaceTemplate.self, from: JSONEncoder().encode(template))
        #expect(decoded == template)
        #expect(decoded.modelID == FaceTemplate.currentModelID)
    }
}
