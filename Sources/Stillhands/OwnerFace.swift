import CoreVideo
import StillhandsCore

struct OwnerFace {
    let engine: FaceEngine
    let template: FaceTemplate

    static func load() -> OwnerFace? {
        guard CameraFeed.isAuthorized, let template = FaceStore.load(), let engine = FaceEngine() else { return nil }
        return OwnerFace(engine: engine, template: template)
    }

    func similarities(in frame: CVPixelBuffer) -> [Float?] {
        engine.clearFaces(in: frame).map { $0.map(template.similarity) }
    }
}
