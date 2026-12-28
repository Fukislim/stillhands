import CoreGraphics
import Testing
@testable import StillhandsCore

@Suite struct FaceAlignmentTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let distortion: CGAffineTransform
        var testDescription: String { name }
    }

    static let cases: [Case] = [
        Case(name: "translation", distortion: CGAffineTransform(translationX: 10, y: -5)),
        Case(name: "scale 2", distortion: CGAffineTransform(scaleX: 2, y: 2)),
        Case(name: "rotation 30°", distortion: CGAffineTransform(rotationAngle: .pi / 6).translatedBy(x: 40, y: -20)),
        Case(name: "all at once", distortion: CGAffineTransform(translationX: 300, y: 120).rotated(by: -0.4).scaledBy(x: 3.5, y: 3.5)),
    ]

    static func distance(_ a: [CGPoint], _ b: [CGPoint]) -> CGFloat {
        zip(a, b).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? .infinity
    }

    @Test func referencePointsGiveIdentity() {
        let t = FaceAlignment.transform(from: FaceAlignment.reference)
        #expect(abs(t.a - 1) < 1e-9 && abs(t.b) < 1e-9 && abs(t.c) < 1e-9 && abs(t.d - 1) < 1e-9)
        #expect(abs(t.tx) < 1e-9 && abs(t.ty) < 1e-9)
    }

    @Test(arguments: cases) func undoesASimilarity(_ c: Case) {
        let source = FaceAlignment.reference.map { $0.applying(c.distortion) }
        let t = FaceAlignment.transform(from: source)
        #expect(Self.distance(source.map { $0.applying(t) }, FaceAlignment.reference) < 1e-6)
    }

    @Test func noisyPointsLandClose() {
        let noise: [CGPoint] = [.init(x: 0.8, y: -0.5), .init(x: -0.6, y: 0.9), .init(x: 0.3, y: 0.4), .init(x: -0.9, y: -0.2), .init(x: 0.5, y: -0.7)]
        let source = zip(FaceAlignment.reference, noise).map { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
        let t = FaceAlignment.transform(from: source)
        #expect(Self.distance(source.map { $0.applying(t) }, FaceAlignment.reference) < 1.5)
        #expect(abs(t.a - 1) < 0.05 && abs(t.b) < 0.05)
    }

    @Test(arguments: [
        Array(repeating: CGPoint(x: 5, y: 5), count: 5),
        [CGPoint(x: 1, y: 2)],
        [],
    ])
    func unusablePointsGiveIdentity(_ points: [CGPoint]) {
        #expect(FaceAlignment.transform(from: points) == .identity)
    }
}
