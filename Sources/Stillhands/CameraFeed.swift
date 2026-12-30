import AVFoundation

final class CameraFeed: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    typealias Subscriber = (CVPixelBuffer, Date) -> Void

    let queue = DispatchQueue(label: "io.github.fukislim.stillhands.camera")
    private var subscribers: [UUID: Subscriber] = [:]
    private var session: AVCaptureSession?

    static var isAuthorized: Bool { AVCaptureDevice.authorizationStatus(for: .video) == .authorized }

    static func requestAccess(_ done: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async { done(granted) }
        }
    }

    func subscribe(_ subscriber: @escaping Subscriber) -> UUID {
        let id = UUID()
        queue.async { [self] in
            subscribers[id] = subscriber
            if session == nil { start() }
        }
        return id
    }

    func unsubscribe(_ id: UUID) {
        queue.async { [self] in
            subscribers[id] = nil
            guard subscribers.isEmpty, let session else { return }
            session.stopRunning()
            self.session = nil
        }
    }

    private func start() {
        guard Self.isAuthorized, let device = Self.camera(), let input = try? AVCaptureDeviceInput(device: device) else { return }
        let s = AVCaptureSession()
        let output = AVCaptureVideoDataOutput()
        output.setSampleBufferDelegate(self, queue: queue)
        guard s.canAddInput(input), s.canAddOutput(output) else { return }
        s.addInput(input)
        s.addOutput(output)
        session = s
        s.startRunning()
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let now = Date()
        for subscriber in subscribers.values { subscriber(frame, now) }
    }

    private static func camera() -> AVCaptureDevice? {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera], mediaType: .video, position: .unspecified)
            .devices.first { !$0.isSuspended } ?? AVCaptureDevice.default(for: .video)
    }
}
