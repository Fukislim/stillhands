import CoreGraphics

public enum FaceAlignment {
    public static let size = 112

    public static let reference: [CGPoint] = [
        CGPoint(x: 38.2946, y: 51.6963),
        CGPoint(x: 73.5318, y: 51.5014),
        CGPoint(x: 56.0252, y: 71.7366),
        CGPoint(x: 41.5493, y: 92.3655),
        CGPoint(x: 70.7299, y: 92.2041),
    ]

    public static func transform(from points: [CGPoint]) -> CGAffineTransform {
        guard points.count == reference.count else { return .identity }
        let source = mean(points)
        let target = mean(reference)
        var dot: CGFloat = 0
        var cross: CGFloat = 0
        var spread: CGFloat = 0
        for (s, d) in zip(points, reference) {
            let (sx, sy) = (s.x - source.x, s.y - source.y)
            let (dx, dy) = (d.x - target.x, d.y - target.y)
            dot += sx * dx + sy * dy
            cross += sx * dy - sy * dx
            spread += sx * sx + sy * sy
        }
        guard spread > 0 else { return .identity }
        let a = dot / spread
        let b = cross / spread
        return CGAffineTransform(
            a: a, b: b, c: -b, d: a,
            tx: target.x - (a * source.x - b * source.y),
            ty: target.y - (b * source.x + a * source.y)
        )
    }

    private static func mean(_ points: [CGPoint]) -> CGPoint {
        let n = CGFloat(points.count)
        return CGPoint(x: points.reduce(0) { $0 + $1.x } / n, y: points.reduce(0) { $0 + $1.y } / n)
    }
}
