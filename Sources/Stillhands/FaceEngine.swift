import CoreImage
import CoreML
import StillhandsCore
import Vision

struct FaceReading {
    let embedding: [Float]
    let openness: Float
    let usable: Bool
}

final class FaceEngine {
    static let minWidth: CGFloat = 0.15
    static let maxTilt = 20 * Double.pi / 180

    private let model: MLModel
    private let input: CVPixelBuffer
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let crop = CGRect(x: 0, y: 0, width: FaceAlignment.size, height: FaceAlignment.size)

    init?(modelURL: URL = FaceModelStore.installedURL) {
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuOnly
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, FaceAlignment.size, FaceAlignment.size, kCVPixelFormatType_32BGRA, nil, &buffer)
        guard let model = try? MLModel(contentsOf: modelURL, configuration: configuration), let buffer else { return nil }
        self.model = model
        input = buffer
    }

    func read(_ frame: CVPixelBuffer) -> FaceReading? {
        autoreleasepool {
            guard let face = largest(faces(VNImageRequestHandler(cvPixelBuffer: frame))), Self.isUsable(face) else { return nil }
            return reading(face, in: CIImage(cvPixelBuffer: frame))
        }
    }

    func inspect(_ image: CGImage) -> FaceReading? {
        autoreleasepool { largest(faces(VNImageRequestHandler(cgImage: image))).flatMap { reading($0, in: CIImage(cgImage: image)) } }
    }

    func clearFaces(in frame: CVPixelBuffer) -> [[Float]?] {
        autoreleasepool {
            let image = CIImage(cvPixelBuffer: frame)
            return faces(VNImageRequestHandler(cvPixelBuffer: frame)).map { face in
                Self.isUsable(face) && abs(face.pitch?.doubleValue ?? 0) <= Self.maxTilt ? reading(face, in: image)?.embedding : nil
            }
        }
    }

    func selfTest() -> Bool {
        guard let embedding = embed(CIImage(color: CIColor(red: 0.5, green: 0.5, blue: 0.5)).cropped(to: crop)) else { return false }
        return embedding.count == 128 && embedding.allSatisfy(\.isFinite)
    }

    private func faces(_ handler: VNImageRequestHandler) -> [VNFaceObservation] {
        let request = VNDetectFaceLandmarksRequest()
        try? handler.perform([request])
        return request.results ?? []
    }

    private func largest(_ faces: [VNFaceObservation]) -> VNFaceObservation? {
        faces.max { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height }
    }

    private func reading(_ face: VNFaceObservation, in image: CIImage) -> FaceReading? {
        guard let landmarks = face.landmarks else { return nil }
        let size = image.extent.size
        func points(_ region: VNFaceLandmarkRegion2D?) -> [CGPoint] {
            (region?.pointsInImage(imageSize: size) ?? []).map { CGPoint(x: $0.x, y: size.height - $0.y) }
        }
        let pupils = (points(landmarks.leftPupil) + points(landmarks.rightPupil)).sorted { $0.x < $1.x }
        let lips = points(landmarks.outerLips).sorted { $0.x < $1.x }
        let nose = points(landmarks.nose)
        guard pupils.count == 2, let mouthLeft = lips.first, let mouthRight = lips.last, !nose.isEmpty,
              let openness = Self.openness(points(landmarks.leftEye), points(landmarks.rightEye))
        else { return nil }

        let noseTip = CGPoint(x: nose.map(\.x).reduce(0, +) / CGFloat(nose.count), y: nose.map(\.y).reduce(0, +) / CGFloat(nose.count))
        let alignment = FaceAlignment.transform(from: [pupils[0], pupils[1], noseTip, mouthLeft, mouthRight])
        guard let embedding = embed(aligned(image, alignment)) else { return nil }
        return FaceReading(embedding: embedding, openness: openness, usable: Self.isUsable(face))
    }

    private func aligned(_ image: CIImage, _ alignment: CGAffineTransform) -> CIImage {
        let fromImage = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: image.extent.height)
        let toCrop = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: crop.height)
        return image
            .transformed(by: fromImage.concatenating(alignment).concatenating(toCrop), highQualityDownsample: true)
            .cropped(to: crop)
            .composited(over: CIImage(color: .black).cropped(to: crop))
    }

    private func embed(_ face: CIImage) -> [Float]? {
        context.render(face, to: input, bounds: crop, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        guard let features = try? MLDictionaryFeatureProvider(dictionary: ["face": MLFeatureValue(pixelBuffer: input)]),
              let values = try? model.prediction(from: features).featureValue(for: "embedding")?.multiArrayValue
        else { return nil }
        return (0..<values.count).map { values[$0].floatValue }
    }

    private static func isUsable(_ face: VNFaceObservation) -> Bool {
        face.boundingBox.width >= minWidth
            && abs(face.roll?.doubleValue ?? 0) <= maxTilt
            && abs(face.yaw?.doubleValue ?? 0) <= maxTilt
    }

    private static func openness(_ left: [CGPoint], _ right: [CGPoint]) -> Float? {
        let ratios = [left, right].compactMap { eye -> CGFloat? in
            guard let minX = eye.map(\.x).min(), let maxX = eye.map(\.x).max(),
                  let minY = eye.map(\.y).min(), let maxY = eye.map(\.y).max(), maxX > minX else { return nil }
            return (maxY - minY) / (maxX - minX)
        }
        return ratios.count == 2 ? Float(ratios.reduce(0, +) / 2) : nil
    }
}
