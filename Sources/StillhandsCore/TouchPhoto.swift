import Foundation

public struct TouchPhoto: Equatable, Sendable {
    public enum Subject: Equatable, Sendable { case owner, someoneElse, unclear }

    public static let ownerSimilarity: Float = 0.5
    public static let strangerSimilarity: Float = 0.3

    public let takenAt: Date
    public let faces: [Float?]?

    public init(takenAt: Date, faces: [Float?]? = nil) {
        self.takenAt = takenAt
        self.faces = faces
    }

    public var subject: Subject? {
        guard let faces else { return nil }
        if faces.contains(where: { $0.map { $0 < Self.strangerSimilarity } ?? false }) { return .someoneElse }
        guard faces.count == 1, let similarity = faces[0], similarity >= Self.ownerSimilarity else { return .unclear }
        return .owner
    }

    public var showsOnePersonAtMost: Bool { faces.map { $0.count <= 1 } ?? false }
}
