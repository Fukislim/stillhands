import Foundation

public struct FaceTemplate: Codable, Equatable, Sendable {
    public static let currentModelID = "sface-2021dec"
    public static let threshold: Float = 0.42

    public let modelID: String
    public let embeddings: [[Float]]

    public init(embeddings: [[Float]], modelID: String = Self.currentModelID) {
        self.modelID = modelID
        self.embeddings = embeddings
    }

    public func similarity(to embedding: [Float]) -> Float {
        embeddings.map { Self.cosine($0, embedding) }.max() ?? 0
    }

    public static func cosine(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count else { return 0 }
        let dot = zip(a, b).reduce(0) { $0 + $1.0 * $1.1 }
        let norms = (a.reduce(0) { $0 + $1 * $1 } * b.reduce(0) { $0 + $1 * $1 }).squareRoot()
        return norms > 0 ? dot / norms : 0
    }
}
