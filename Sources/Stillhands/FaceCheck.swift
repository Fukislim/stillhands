import CoreVideo
import Foundation
import StillhandsCore

final class FaceCheck {
    typealias Outcome = FaceAttempt.Outcome

    private final class Run {
        var attempt: FaceAttempt
        var subscription: UUID?
        var timer: DispatchSourceTimer?

        init(attempt: FaceAttempt) { self.attempt = attempt }
    }

    private let feed: CameraFeed
    private var current: Run?

    var isRunning: Bool { current != nil }

    init(feed: CameraFeed) { self.feed = feed }

    func start(engine: FaceEngine, template: FaceTemplate, onFrame: ((CVPixelBuffer) -> Void)? = nil, _ handler: @escaping (Outcome) -> Void) {
        guard current == nil else { return }
        let run = Run(attempt: FaceAttempt(startedAt: Date(), threshold: FaceTemplate.threshold))
        current = run
        let feed = feed

        let deliver: (Outcome?) -> Void = { [weak self] outcome in
            guard let outcome else { return }
            if outcome != .recognized { Self.stop(run, feed) }
            DispatchQueue.main.async { self?.report(outcome, of: run, to: handler) }
        }

        feed.queue.async {
            run.subscription = feed.subscribe { frame, time in
                onFrame?(frame)
                let frame = engine.read(frame).map { FaceAttempt.Frame.face(similarity: template.similarity(to: $0.embedding), openness: $0.openness) }
                deliver(run.attempt.add(frame ?? .noFace, at: time))
            }
            let timer = DispatchSource.makeTimerSource(queue: feed.queue)
            timer.schedule(deadline: .now() + 0.25, repeating: 0.25)
            timer.setEventHandler { deliver(run.attempt.expire(at: Date())) }
            timer.resume()
            run.timer = timer
        }
    }

    func cancel() {
        guard let run = current else { return }
        current = nil
        feed.queue.async { [feed] in Self.stop(run, feed) }
    }

    private func report(_ outcome: Outcome, of run: Run, to handler: (Outcome) -> Void) {
        guard current === run else { return }
        if outcome != .recognized { current = nil }
        handler(outcome)
    }

    private static func stop(_ run: Run, _ feed: CameraFeed) {
        if let subscription = run.subscription { feed.unsubscribe(subscription) }
        run.subscription = nil
        run.timer?.cancel()
        run.timer = nil
    }
}
