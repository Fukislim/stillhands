import Foundation

public struct FaceEnrollment: Sendable {
    public static let samples = 5
    public static let spacing: TimeInterval = 0.3
    public static let timeout: TimeInterval = 30

    private let startedAt: Date
    private var embeddings: [[Float]] = []
    private var lastSample: Date?

    public init(startedAt: Date) { self.startedAt = startedAt }

    public var progress: Double { Double(embeddings.count) / Double(Self.samples) }

    public func hasExpired(at time: Date) -> Bool {
        time.timeIntervalSince(startedAt) >= Self.timeout
    }

    public mutating func add(_ embedding: [Float], at time: Date) -> FaceTemplate? {
        guard embeddings.count < Self.samples, lastSample.map({ time.timeIntervalSince($0) >= Self.spacing }) ?? true else { return nil }
        embeddings.append(embedding)
        lastSample = time
        return embeddings.count == Self.samples ? FaceTemplate(embeddings: embeddings) : nil
    }
}
