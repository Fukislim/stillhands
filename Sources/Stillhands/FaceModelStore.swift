import CoreML
import CryptoKit
import Foundation

enum FaceModelStore {
    static let downloadURL = URL(string: "https://github.com/fukislim/stillhands/releases/download/face-model-1/FaceModel.mlpackage.zip")!
    static let sha256 = "b824c7be66464cceb9ec8d2799682d15de39da40723c8080820170fd98df350a"
    static let downloadSize = "18 MB"
    static let installedURL = PrivateFolder.support.appending(path: "FaceModel.mlmodelc")

    enum Failure: LocalizedError {
        case download, mismatch, unusable

        var errorDescription: String? {
            switch self {
            case .download: "Couldn't download the face model. Check your internet connection and try again."
            case .mismatch: "The download wasn't the expected face model, so nothing was installed."
            case .unusable: "The face model doesn't work on this Mac."
            }
        }
    }

    static var isInstalled: Bool { FileManager.default.fileExists(atPath: installedURL.path) }

    static func remove() {
        try? FileManager.default.removeItem(at: installedURL)
    }

    static func install(from source: URL = downloadURL, progress: @escaping (Double) -> Void = { _ in }) async throws {
        let data = source.isFileURL ? try read(source) : try await download(source, progress: progress)
        guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == sha256 else { throw Failure.mismatch }

        let fm = FileManager.default
        let work = fm.temporaryDirectory.appending(path: "Stillhands-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: work) }
        let compiled: URL
        do {
            try fm.createDirectory(at: work, withIntermediateDirectories: true)
            let zip = work.appending(path: "FaceModel.mlpackage.zip")
            try data.write(to: zip)
            try unzip(zip, into: work)
            compiled = try await MLModel.compileModel(at: work.appending(path: "FaceModel.mlpackage"))
        } catch {
            throw Failure.unusable
        }
        defer { try? fm.removeItem(at: compiled) }
        guard FaceEngine(modelURL: compiled)?.selfTest() == true else { throw Failure.unusable }

        PrivateFolder.prepare(PrivateFolder.support)
        try? fm.removeItem(at: installedURL)
        try fm.moveItem(at: compiled, to: installedURL)
    }

    private static func read(_ file: URL) throws -> Data {
        guard let data = try? Data(contentsOf: file) else { throw Failure.download }
        return data
    }

    private static func unzip(_ zip: URL, into folder: URL) throws {
        let ditto = try Process.run(URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-x", "-k", zip.path, folder.path])
        ditto.waitUntilExit()
        guard ditto.terminationStatus == 0 else { throw Failure.unusable }
    }

    private static func download(_ url: URL, progress: @escaping (Double) -> Void) async throws -> Data {
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let pending = PendingDownload()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task = session.downloadTask(with: url) { file, response, _ in
                    guard (response as? HTTPURLResponse)?.statusCode == 200, let file, let data = try? Data(contentsOf: file) else {
                        return continuation.resume(throwing: Failure.download)
                    }
                    continuation.resume(returning: data)
                }
                pending.start(task, progress: progress)
            }
        } onCancel: {
            pending.cancel()
        }
    }
}

private final class PendingDownload: @unchecked Sendable {
    private let lock = NSLock()
    private var task: URLSessionTask?
    private var observation: NSKeyValueObservation?
    private var cancelled = false

    func start(_ task: URLSessionTask, progress: @escaping (Double) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        self.task = task
        observation = task.progress.observe(\.fractionCompleted) { p, _ in progress(p.fractionCompleted) }
        cancelled ? task.cancel() : task.resume()
    }

    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        cancelled = true
        task?.cancel()
    }
}
