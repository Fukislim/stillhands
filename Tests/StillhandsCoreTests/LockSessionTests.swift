import Foundation
import Testing
@testable import StillhandsCore

@Suite struct LockSessionTests {
    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        var touchID = false
        let events: [LockSession.Event]
        let effects: [LockSession.Effect]
        let phase: LockSession.Phase
        var testDescription: String { name }
    }

    static let cases: [Case] = [
        Case(name: "unlock without Touch ID", events: [.unlockRequested],
             effects: [.unlock(message: "Unlocked")], phase: .unlocked),
        Case(name: "safety timer", events: [.safetyTimer],
             effects: [.unlock(message: "Unlocked (safety timer)")], phase: .unlocked),
        Case(name: "Touch ID verified", touchID: true, events: [.unlockRequested, .touchID(.verified)],
             effects: [.verify, .unlock(message: "Unlocked")], phase: .unlocked),
        Case(name: "repeated request while verifying is ignored", touchID: true,
             events: [.unlockRequested, .unlockRequested],
             effects: [.verify, .none], phase: .verifying),
        Case(name: "failed Touch ID stays locked and can retry", touchID: true,
             events: [.unlockRequested, .touchID(.failed), .unlockRequested],
             effects: [.verify, .stillLocked, .verify], phase: .verifying),
        Case(name: "Touch ID unavailable unlocks", touchID: true, events: [.unlockRequested, .touchID(.unavailable)],
             effects: [.verify, .unlock(message: "Unlocked (Touch ID unavailable)")], phase: .unlocked),
        Case(name: "safety timer while verifying, then stale result", touchID: true,
             events: [.unlockRequested, .safetyTimer, .touchID(.failed)],
             effects: [.verify, .unlock(message: "Unlocked (safety timer)"), .none], phase: .unlocked),
        Case(name: "quit skips Touch ID", touchID: true, events: [.quit],
             effects: [.unlock(message: "Unlocked")], phase: .unlocked),
        Case(name: "Touch ID result without a request is ignored", touchID: true, events: [.touchID(.verified)],
             effects: [.none], phase: .locked),
        Case(name: "face unlocks", events: [.faceVerified],
             effects: [.unlock(message: "Unlocked with face")], phase: .unlocked),
        Case(name: "face unlocks while Touch ID is asked", touchID: true, events: [.unlockRequested, .faceVerified, .touchID(.failed)],
             effects: [.verify, .unlock(message: "Unlocked with face"), .none], phase: .unlocked),
        Case(name: "face result after unlock is ignored", events: [.unlockRequested, .faceVerified],
             effects: [.unlock(message: "Unlocked"), .none], phase: .unlocked),
    ]

    static let start = Date(timeIntervalSince1970: 0)

    @Test(arguments: cases) func transitions(_ c: Case) {
        var session = LockSession()
        session.lock(at: Self.start, requireTouchID: c.touchID)
        #expect(c.events.map { session.handle($0) } == c.effects)
        #expect(session.phase == c.phase)
    }

    @Test func eventsWhileUnlockedDoNothing() {
        var session = LockSession()
        #expect([.unlockRequested, .safetyTimer, .quit, .touchID(.verified), .faceVerified].map { session.handle($0) } == [LockSession.Effect](repeating: .none, count: 5))
        #expect(session.phase == .unlocked)
    }

    @Test(arguments: [
        ([], "Unlocked"),
        ([0, 1], "Unlocked, touched once while locked"),
        ([0, 5, 10], "Unlocked, touched 3× while locked"),
    ] as [([TimeInterval], String)])
    func unlockMessageCountsTouches(offsets: [TimeInterval], message: String) {
        var session = LockSession()
        session.lock(at: Self.start, requireTouchID: false)
        for offset in offsets { _ = session.touch(at: Self.start.addingTimeInterval(offset)) }
        #expect(session.handle(.unlockRequested) == .unlock(message: message))
    }

    @Test func lettingGoRightAfterLockingIsNotATouch() {
        var session = LockSession()
        session.lock(at: Self.start, requireTouchID: false)
        #expect([0, 1.9, 2, 60].map { session.isSettling(at: Self.start.addingTimeInterval($0)) } == [true, true, false, false])
    }

    @Test func savedPhotosBelongToTheLockTheyWereTakenIn() {
        var session = LockSession()
        session.photoSaved(Self.photo(0))
        #expect(session.photos.isEmpty)

        session.lock(at: Self.start, requireTouchID: false)
        session.photoSaved(Self.photo(5))
        _ = session.handle(.unlockRequested)
        session.photoSaved(Self.photo(10))
        #expect(session.photos.count == 2)

        session.lock(at: Self.start.addingTimeInterval(60), requireTouchID: false)
        session.photoSaved(Self.photo(10))
        #expect(session.photos.isEmpty)
    }

    static func photo(_ offset: TimeInterval, _ faces: [Float?]? = nil) -> TouchPhoto {
        TouchPhoto(takenAt: start.addingTimeInterval(offset), faces: faces)
    }

    @Test(arguments: [
        ([], ""),
        ([nil], ""),
        ([[0.8]], ""),
        ([[0.1]], ". Someone else in 1 photo"),
        ([[0.8], [0.1], [0.8, 0.1]], ". Someone else in 2 photos"),
        ([[nil]], ". 1 photo unclear"),
        ([[], [0.4]], ". 2 photos unclear"),
        ([[0.1], [], [nil]], ". Someone else in 1 photo, 2 unclear"),
    ] as [([[Float?]?], String)])
    func unlockMessageNamesOtherPeople(photos: [[Float?]?], summary: String) {
        var session = LockSession()
        session.lock(at: Self.start, requireTouchID: false)
        for faces in photos { session.photoSaved(Self.photo(1, faces)) }
        #expect(session.handle(.unlockRequested) == .unlock(message: "Unlocked" + summary))
    }

    @Test(arguments: [
        (.unlockRequested, true),
        (.faceVerified, true),
        (.safetyTimer, false),
        (.quit, false),
    ] as [(LockSession.Event, Bool)])
    func onlyTheOwnerUnlockingDropsTheirPhotos(event: LockSession.Event, drops: Bool) {
        var session = LockSession()
        session.lock(at: Self.start, requireTouchID: false)
        let all = [Self.photo(1, [0.8]), Self.photo(40, [0.1]), Self.photo(80, []), Self.photo(120)]
        all.forEach { session.photoSaved($0) }
        let whileLocked = session.takeOwnPhotos()
        _ = session.handle(event)
        let afterwards = session.takeOwnPhotos()
        #expect(whileLocked.isEmpty)
        #expect(afterwards == (drops ? [all[0]] : []))
        #expect(session.photos == (drops ? Array(all.dropFirst()) : all))
    }

    @Test(arguments: [
        (10, [0.4], true),
        (10, [nil], true),
        (10, [], true),
        (10, [0.2], false),
        (10, [0.8, 0.2], false),
        (3, [0.4], false),
    ] as [(TimeInterval, [Float?], Bool)])
    func aPhotoFromTheAttemptThatUnlockedIsTheOwner(takenAt: TimeInterval, faces: [Float?], dropped: Bool) {
        var session = LockSession()
        session.lock(at: Self.start, requireTouchID: false)
        let started = session.startFaceAttempt(at: Self.start.addingTimeInterval(10))
        _ = session.handle(.faceVerified)
        session.photoSaved(Self.photo(takenAt, faces))
        let own = session.takeOwnPhotos()
        #expect(started)
        #expect(own.count == (dropped ? 1 : 0))
    }

    @Test func faceAttemptsArePacedPerLock() {
        var session = LockSession()
        let whileUnlocked = session.startFaceAttempt(at: Self.start)
        session.lock(at: Self.start, requireTouchID: false)
        let whileLocked = [0, 5, 12].map { session.startFaceAttempt(at: Self.start.addingTimeInterval($0)) }
        session.lock(at: Self.start.addingTimeInterval(13), requireTouchID: false)
        let afterLockingAgain = session.startFaceAttempt(at: Self.start.addingTimeInterval(14))
        #expect(!whileUnlocked)
        #expect(whileLocked == [true, false, true])
        #expect(afterLockingAgain)
    }

    @Test(arguments: [
        ([0, 5], 5, [6], "Unlocked with face, touched once while locked"),
        ([5], 5, [6], "Unlocked with face"),
        ([0], 5, [], "Unlocked with face, touched once while locked"),
        ([0, 3, 6], 7, [], "Unlocked with face, touched 2× while locked"),
    ] as [([TimeInterval], TimeInterval, [TimeInterval], String)])
    func faceUnlockLeavesOutTheOwnersTouch(before: [TimeInterval], startedAt: TimeInterval, after: [TimeInterval], message: String) {
        var session = LockSession()
        session.lock(at: Self.start, requireTouchID: false)
        for offset in before { _ = session.touch(at: Self.start.addingTimeInterval(offset)) }
        let started = session.startFaceAttempt(at: Self.start.addingTimeInterval(startedAt))
        for offset in after { _ = session.touch(at: Self.start.addingTimeInterval(offset)) }
        let effect = session.handle(.faceVerified)
        #expect(started)
        #expect(effect == .unlock(message: message))
    }
}
