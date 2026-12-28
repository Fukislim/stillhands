import CoreImage
import Foundation
import StillhandsCore

final class FaceSetup: ObservableObject, @unchecked Sendable {
    static let caveat = "Less secure and less battle-tested than Touch ID: a video of you can fool it."

    enum Retry: Equatable { case download, enroll }

    enum Stage: Equatable {
        case consent
        case downloading(Double)
        case cameraDenied
        case enrolling(Double)
        case trying(recognized: Bool)
        case failed(String, retry: Retry)
    }

    @Published private(set) var stage: Stage?
    @Published private(set) var preview: CGImage?

    private let state: AppState
    private let feed: CameraFeed
    private let check: FaceCheck
    private let previewer = Previewer()
    private var engine: FaceEngine?
    private var download: Task<Void, Never>?
    private var enrollment: (subscription: UUID, progress: FaceEnrollment)?
    private var generation = 0

    init(state: AppState, feed: CameraFeed) {
        self.state = state
        self.feed = feed
        check = FaceCheck(feed: feed)
    }

    var isReady: Bool { FaceModelStore.isInstalled && FaceStore.load() != nil }

    func turnOn() {
        if isReady { state.unlockWithFace = true } else { begin() }
    }

    func begin() {
        cancel()
        if FaceModelStore.isInstalled { askForCamera() } else { stage = .consent }
    }

    func startDownload() {
        let run = nextRun()
        stage = .downloading(0)
        download = Task { [weak self] in
            do {
                try await FaceModelStore.install { progress in
                    DispatchQueue.main.async { self?.update(run) { $0.stage = .downloading(progress) } }
                }
                DispatchQueue.main.async { self?.update(run) { $0.askForCamera() } }
            } catch {
                DispatchQueue.main.async { self?.update(run) { $0.fail(error.localizedDescription, retry: .download) } }
            }
        }
    }

    func retry() {
        if case .failed(_, .download) = stage { startDownload() } else { askForCamera() }
    }

    func cancel() {
        nextRun()
        download?.cancel()
        download = nil
        stopEnrollment()
        check.cancel()
        engine = nil
        stage = nil
        preview = nil
    }

    func removeData() {
        cancel()
        FaceStore.delete()
        FaceModelStore.remove()
        state.unlockWithFace = false
    }

    private func askForCamera() {
        let run = nextRun()
        CameraFeed.requestAccess { [weak self] granted in
            self?.state.cameraAllowed = granted
            self?.update(run) { granted ? $0.enroll() : ($0.stage = .cameraDenied) }
        }
    }

    private func enroll() {
        guard let engine = engine ?? FaceEngine() else { return fail(FaceModelStore.Failure.unusable.localizedDescription, retry: .download) }
        self.engine = engine
        let run = nextRun()
        stage = .enrolling(0)
        let subscription = feed.subscribe { [weak self, previewer] frame, time in
            self?.show(previewer.image(from: frame, at: time), run)
            guard let reading = engine.read(frame) else { return }
            DispatchQueue.main.async { self?.update(run) { $0.collect(reading.embedding, at: time) } }
        }
        enrollment = (subscription, FaceEnrollment())
        DispatchQueue.main.asyncAfter(deadline: .now() + FaceEnrollment.timeout) { [weak self] in
            self?.update(run) { $0.fail("Couldn't see your face clearly. More light helps.", retry: .enroll) }
        }
    }

    private func collect(_ embedding: [Float], at time: Date) {
        guard var current = enrollment else { return }
        let template = current.progress.add(embedding, at: time)
        enrollment = current
        if let template {
            stopEnrollment()
            tryOut(template)
        } else {
            stage = .enrolling(current.progress.progress)
        }
    }

    private func tryOut(_ template: FaceTemplate) {
        guard let engine else { return }
        let run = nextRun()
        stage = .trying(recognized: false)
        check.start(engine: engine, template: template, onFrame: { [weak self, previewer] frame in
            self?.show(previewer.image(from: frame, at: Date()), run)
        }) { [weak self] outcome in
            self?.update(run) { setup in
                switch outcome {
                case .recognized: setup.stage = .trying(recognized: true)
                case .verified: setup.save(template)
                case .ended: setup.fail("That didn't work. More light helps, and blink quickly.", retry: .enroll)
                }
            }
        }
    }

    private func save(_ template: FaceTemplate) {
        do {
            try FaceStore.save(template)
            state.unlockWithFace = true
            cancel()
        } catch {
            fail("Couldn't save your face: \(error.localizedDescription)", retry: .enroll)
        }
    }

    private func fail(_ message: String, retry: Retry) {
        nextRun()
        stopEnrollment()
        check.cancel()
        preview = nil
        stage = .failed(message, retry: retry)
    }

    private func stopEnrollment() {
        if let enrollment { feed.unsubscribe(enrollment.subscription) }
        enrollment = nil
    }

    private func show(_ image: CGImage?, _ run: Int) {
        guard let image else { return }
        DispatchQueue.main.async { [weak self] in self?.update(run) { $0.preview = image } }
    }

    private func update(_ run: Int, _ change: (FaceSetup) -> Void) {
        if run == generation { change(self) }
    }

    @discardableResult private func nextRun() -> Int {
        generation += 1
        return generation
    }
}

private final class Previewer {
    private let context = CIContext()
    private var last = Date.distantPast

    func image(from frame: CVPixelBuffer, at time: Date) -> CGImage? {
        guard time.timeIntervalSince(last) >= 1.0 / 15 else { return nil }
        last = time
        let image = CIImage(cvPixelBuffer: frame)
        let scale = 360 / image.extent.height
        let mirrored = image.transformed(by: CGAffineTransform(scaleX: -scale, y: scale))
        return context.createCGImage(mirrored, from: mirrored.extent)
    }
}
