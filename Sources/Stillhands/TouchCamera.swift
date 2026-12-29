import AppKit
import CoreImage
import StillhandsCore

final class TouchCamera {
    static let folder = URL.picturesDirectory.appending(path: "Stillhands")
    static let warmUp: TimeInterval = 1
    static let giveUp: TimeInterval = 10

    var onSaved: (TouchPhoto) -> Void = { _ in }
    private let feed: CameraFeed
    private let archive = PhotoArchive()
    private let queue = DispatchQueue(label: "io.github.fukislim.stillhands.photos")
    private lazy var context = CIContext()
    private var subscription: UUID?
    private var touchedAt = Date()
    private var owner: OwnerFace?
    private var firstFrameAt: Date?

    init(feed: CameraFeed) { self.feed = feed }

    static func showPhotos() {
        PrivateFolder.prepare(folder)
        NSWorkspace.shared.open(folder)
    }

    func prune() {
        let now = Date()
        queue.async { [archive] in
            guard FileManager.default.fileExists(atPath: Self.folder.path) else { return }
            PrivateFolder.prepare(Self.folder)
            let names = (try? FileManager.default.contentsOfDirectory(atPath: Self.folder.path)) ?? []
            for name in archive.expired(names, now: now) {
                try? FileManager.default.removeItem(at: Self.folder.appending(path: name))
            }
        }
    }

    func delete(_ photos: [TouchPhoto]) {
        queue.async { [archive] in
            for photo in photos {
                let file = Self.folder.appending(path: archive.path(for: photo.takenAt))
                try? FileManager.default.removeItem(at: file)
                rmdir(file.deletingLastPathComponent().path)
            }
        }
    }

    func snap(at now: Date, owner: OwnerFace?) {
        feed.queue.async { [self] in
            guard subscription == nil, CameraFeed.isAuthorized else { return }
            touchedAt = now
            self.owner = owner
            firstFrameAt = nil
            let id = feed.subscribe { [weak self] frame, time in self?.received(frame, at: time) }
            subscription = id
            feed.queue.asyncAfter(deadline: .now() + Self.giveUp) { [self] in
                if subscription == id { finish() }
            }
        }
    }

    private func received(_ frame: CVPixelBuffer, at time: Date) {
        guard subscription != nil else { return }
        let first = firstFrameAt ?? time
        firstFrameAt = first
        guard time.timeIntervalSince(first) >= Self.warmUp else { return }

        finish()
        let image = CIImage(cvPixelBuffer: frame)
        let photo = TouchPhoto(takenAt: touchedAt, faces: owner?.similarities(in: frame))
        owner = nil
        queue.async { [self] in
            if (try? save(image, takenAt: photo.takenAt)) != nil {
                DispatchQueue.main.async { self.onSaved(photo) }
            }
        }
    }

    private func finish() {
        if let subscription { feed.unsubscribe(subscription) }
        subscription = nil
    }

    private func save(_ image: CIImage, takenAt: Date) throws {
        let file = Self.folder.appending(path: archive.path(for: takenAt))
        PrivateFolder.prepare(Self.folder)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try context.writeJPEGRepresentation(of: image, to: file, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
    }
}
