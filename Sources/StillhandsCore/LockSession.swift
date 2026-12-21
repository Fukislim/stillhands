import Foundation

public struct LockSession: Sendable {
    public enum Phase: Equatable, Sendable { case unlocked, locked, verifying }
    public enum Verification: Equatable, Sendable { case verified, unavailable, failed }
    public enum Event: Equatable, Sendable { case unlockRequested, safetyTimer, quit, touchID(Verification), faceVerified }
    public enum Effect: Equatable, Sendable { case none, verify, stillLocked, unlock(message: String) }

    public private(set) var phase = Phase.unlocked
    public private(set) var savedPhotos = 0
    private var requireTouchID = false
    private var lockedAt: Date?
    private var touchLog = TouchLog()
    private var pacer = AttemptPacer()
    private var touchesBeforeFace = 0

    public init() {}

    public mutating func lock(at now: Date, requireTouchID: Bool) {
        phase = .locked
        self.requireTouchID = requireTouchID
        lockedAt = now
        touchLog = TouchLog()
        pacer = AttemptPacer()
        touchesBeforeFace = 0
        savedPhotos = 0
    }

    public mutating func touch(at now: Date) -> Bool {
        touchLog.touch(at: now)
    }

    public mutating func startFaceAttempt(at now: Date) -> Bool {
        guard phase != .unlocked, pacer.mayStart(at: now) else { return false }
        touchesBeforeFace = touchLog.touchesBeforeBurst(at: now)
        return true
    }

    public mutating func photoSaved(takenAt: Date) {
        guard let lockedAt, takenAt >= lockedAt else { return }
        savedPhotos += 1
    }

    public mutating func handle(_ event: Event) -> Effect {
        switch (phase, event) {
        case (.unlocked, _), (.locked, .touchID), (.verifying, .unlockRequested):
            return .none
        case (.locked, .unlockRequested) where requireTouchID:
            phase = .verifying
            return .verify
        case (_, .faceVerified):
            return unlock("Unlocked with face", touches: touchesBeforeFace)
        case (.verifying, .touchID(.failed)):
            phase = .locked
            return .stillLocked
        case (_, .touchID(.unavailable)):
            return unlock("Unlocked (Touch ID unavailable)")
        case (_, .safetyTimer):
            return unlock("Unlocked (safety timer)")
        case (_, .unlockRequested), (_, .quit), (_, .touchID(.verified)):
            return unlock("Unlocked")
        }
    }

    private mutating func unlock(_ message: String) -> Effect {
        unlock(message, touches: touchLog.touches)
    }

    private mutating func unlock(_ message: String, touches: Int) -> Effect {
        phase = .unlocked
        return .unlock(message: message + Self.touchSummary(touches))
    }

    private static func touchSummary(_ touches: Int) -> String {
        switch touches {
        case 0: ""
        case 1: ", touched once while locked"
        default: ", touched \(touches)× while locked"
        }
    }
}
