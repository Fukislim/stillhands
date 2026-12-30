import Foundation

public struct LockSession: Sendable {
    public enum Phase: Equatable, Sendable { case unlocked, locked, verifying }
    public enum Verification: Equatable, Sendable { case verified, unavailable, failed }
    public enum Event: Equatable, Sendable { case unlockRequested, safetyTimer, quit, touchID(Verification), faceVerified }
    public enum Effect: Equatable, Sendable { case none, verify, stillLocked, unlock(message: String) }

    public static let settleTime: TimeInterval = 2

    public private(set) var phase = Phase.unlocked
    public private(set) var photos: [TouchPhoto] = []
    private var requireTouchID = false
    private var lockedAt: Date?
    private var touchLog = TouchLog()
    private var pacer = AttemptPacer()
    private var touchesBeforeFace = 0
    private var faceAttemptAt = Date.distantFuture
    private var faceVerified = false
    private var ownerUnlocked = false

    public init() {}

    public mutating func lock(at now: Date, requireTouchID: Bool) {
        phase = .locked
        self.requireTouchID = requireTouchID
        lockedAt = now
        touchLog = TouchLog()
        pacer = AttemptPacer()
        touchesBeforeFace = 0
        faceAttemptAt = .distantFuture
        faceVerified = false
        ownerUnlocked = false
        photos = []
    }

    public func isSettling(at now: Date) -> Bool {
        lockedAt.map { now.timeIntervalSince($0) < Self.settleTime } ?? false
    }

    public mutating func touch(at now: Date) -> Bool {
        touchLog.touch(at: now)
    }

    public mutating func startFaceAttempt(at now: Date) -> Bool {
        guard phase != .unlocked, pacer.mayStart(at: now) else { return false }
        touchesBeforeFace = touchLog.touchesBeforeBurst(at: now)
        faceAttemptAt = now
        return true
    }

    public mutating func photoSaved(_ photo: TouchPhoto) {
        guard let lockedAt, photo.takenAt >= lockedAt else { return }
        photos.append(photo)
    }

    public mutating func takeOwnPhotos() -> [TouchPhoto] {
        guard ownerUnlocked else { return [] }
        let own = photos.filter { subject(of: $0) == .owner }
        photos.removeAll(where: own.contains)
        return own
    }

    private func subject(of photo: TouchPhoto) -> TouchPhoto.Subject? {
        let isOwner = faceVerified && photo.takenAt >= faceAttemptAt && photo.showsOnePersonAtMost && photo.subject != .someoneElse
        return isOwner ? .owner : photo.subject
    }

    public mutating func handle(_ event: Event) -> Effect {
        switch (phase, event) {
        case (.unlocked, _), (.locked, .touchID), (.verifying, .unlockRequested):
            return .none
        case (.locked, .unlockRequested) where requireTouchID:
            phase = .verifying
            return .verify
        case (_, .faceVerified):
            faceVerified = true
            return unlock("Unlocked with face", touches: touchesBeforeFace)
        case (.verifying, .touchID(.failed)):
            phase = .locked
            return .stillLocked
        case (_, .touchID(.unavailable)):
            return unlock("Unlocked (Touch ID unavailable)")
        case (_, .safetyTimer):
            return unlock("Unlocked (safety timer)", byOwner: false)
        case (_, .quit):
            return unlock("Unlocked", byOwner: false)
        case (_, .unlockRequested), (_, .touchID(.verified)):
            return unlock("Unlocked")
        }
    }

    private mutating func unlock(_ message: String, touches: Int? = nil, byOwner: Bool = true) -> Effect {
        phase = .unlocked
        ownerUnlocked = byOwner
        return .unlock(message: message + Self.touchSummary(touches ?? touchLog.touches) + photoSummary)
    }

    private var photoSummary: String {
        let subjects = photos.map(subject(of:))
        let others = subjects.count { $0 == .someoneElse }
        let unclear = subjects.count { $0 == .unclear }
        func amount(_ count: Int) -> String { count == 1 ? "1 photo" : "\(count) photos" }
        return switch (others, unclear) {
        case (0, 0): ""
        case (0, _): ". \(amount(unclear)) unclear"
        case (_, 0): ". Someone else in \(amount(others))"
        default: ". Someone else in \(amount(others)), \(unclear) unclear"
        }
    }

    private static func touchSummary(_ touches: Int) -> String {
        switch touches {
        case 0: ""
        case 1: ", touched once while locked"
        default: ", touched \(touches)× while locked"
        }
    }
}
