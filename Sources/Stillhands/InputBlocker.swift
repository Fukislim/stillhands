import AppKit
import Carbon
import Combine
import IOKit.pwr_mgt
import StillhandsCore

final class InputBlocker {
    var onAccessLost: () -> Void = {}
    private let state: AppState
    private let hud: HUD
    private let cover: ScreenCover
    private let camera: TouchCamera
    private let faceCheck: FaceCheck
    private let touchID = TouchID()
    private var face: OwnerFace?
    private var showsBlinkPrompt = false
    private var session = LockSession()
    private var policy: EventPolicy
    private var tap: CFMachPort?
    private var lockPoint = CGPoint.zero
    private var sleepAssertion: IOPMAssertionID = 0
    private var autoUnlockTimer: Timer?
    private var bag: Set<AnyCancellable> = []

    init(state: AppState, hud: HUD, cover: ScreenCover, camera: TouchCamera, faceCheck: FaceCheck) {
        self.state = state
        self.hud = hud
        self.cover = cover
        self.camera = camera
        self.faceCheck = faceCheck
        policy = EventPolicy(shortcut: state.shortcut)
        camera.onSaved = { [weak self] in self?.photoSaved($0) }
        state.$shortcut.sink { [weak self] in self?.policy.shortcut = $0 }.store(in: &bag)
        state.$isRecording.sink { [weak self] in self?.policy.isRecording = $0 }.store(in: &bag)
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .sink { [weak self] _ in self?.catchUpAfterSleep() }
            .store(in: &bag)
    }

    private static let kinds: [StillhandsCore.EventKind: [NSEvent.EventType]] = [
        .click: [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp],
        .pointerMove: [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged],
        .scroll: [.scrollWheel],
        .gesture: [.rotate, .beginGesture, .endGesture, .gesture, .magnify, .swipe, .smartMagnify, .pressure],
    ]

    private static let eventMask: CGEventMask = ([.keyDown, .keyUp, .flagsChanged, .systemDefined] + kinds.values.joined())
        .reduce(0) { $0 | (1 << $1.rawValue) }

    func start() -> Bool {
        guard tap == nil else { return true }
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            let blocker = Unmanaged<InputBlocker>.fromOpaque(userInfo!).takeUnretainedValue()
            return blocker.handle(type: type, event: event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: Self.eventMask, callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            state.tapError = "Couldn't start. Remove Stillhands from Accessibility and add it again."
            return false
        }
        self.tap = tap
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        state.tapError = nil
        return true
    }

    func stop() {
        perform(session.handle(.quit))
        dropTap()
    }

    private func dropTap() {
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
    }

    private func isBlockingPossible(with tap: CFMachPort) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        CGEvent.tapEnable(tap: tap, enable: true)
        return CGEvent.tapIsEnabled(tap: tap)
    }

    private func catchUpAfterSleep() {
        guard let end = state.autoUnlockAt else { return }
        autoUnlockTimer?.fireDate = end
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        switch policy.decide(Self.kind(of: type, event), at: ProcessInfo.processInfo.systemUptime) {
        case .pass:
            return Unmanaged.passUnretained(event)
        case .swallow:
            return nil
        case .block:
            noteTouch()
            return nil
        case .blockAndWarp:
            noteTouch()
            CGWarpMouseCursorPosition(lockPoint)
            return nil
        case .toggle:
            session.phase == .unlocked ? lock() : requestUnlock()
            return nil
        }
    }

    private static func kind(of type: CGEventType, _ event: CGEvent) -> StillhandsCore.EventKind {
        switch NSEvent.EventType(rawValue: UInt(type.rawValue)) {
        case .keyDown:
            return .keyDown(
                keyCode: UInt16(event.getIntegerValueField(.keyboardEventKeycode)),
                flags: event.flags.rawValue,
                autorepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            )
        case .keyUp: return .keyUp(keyCode: UInt16(event.getIntegerValueField(.keyboardEventKeycode)))
        case .flagsChanged: return .modifiers(flags: event.flags.rawValue)
        case .systemDefined: return .systemDefined(subtype: NSEvent(cgEvent: event)?.subtype.rawValue ?? 0)
        case let t: return kinds.first { $0.value.contains { $0 == t } }?.key ?? .other
        }
    }

    private func noteTouch() {
        let now = Date()
        guard !session.isSettling(at: now) else { return }
        if session.touch(at: now) && state.photoOnTouch { camera.snap(at: now, owner: face) }
        startFaceCheck(at: now)
    }

    private func startFaceCheck(at now: Date) {
        guard let face, !faceCheck.isRunning, session.startFaceAttempt(at: now) else { return }
        faceCheck.start(engine: face.engine, template: face.template) { [weak self] outcome in
            guard let self else { return }
            switch outcome {
            case .recognized:
                showsBlinkPrompt = true
                hud.show("Blink \(FaceAttempt.blinksNeeded) times quickly", symbol: "eye", duration: nil)
            case .blinked:
                break
            case .verified:
                perform(session.handle(.faceVerified))
            case .ended:
                if showsBlinkPrompt { hud.hide() }
                showsBlinkPrompt = false
            }
        }
    }

    private func photoSaved(_ photo: TouchPhoto) {
        session.photoSaved(photo)
        dropOwnPhotos()
    }

    private func dropOwnPhotos() {
        camera.delete(session.takeOwnPhotos())
        state.photosWhileLocked = session.photos.count
    }

    func requestUnlock() {
        perform(session.handle(.unlockRequested))
    }

    private func perform(_ effect: LockSession.Effect) {
        switch effect {
        case .none:
            break
        case .verify:
            cover.hide()
            touchID.verify { [weak self] result in
                guard let self else { return }
                perform(session.handle(.touchID(result)))
            }
            if session.phase != .unlocked { startFaceCheck(at: Date()) }
        case .stillLocked:
            if state.blackOut { cover.show() }
            showsBlinkPrompt = false
            hud.show("Still locked", symbol: "lock.fill")
        case let .unlock(message):
            unlock(message: message)
        }
    }

    func lock() {
        guard let tap, session.phase == .unlocked else { return }
        guard isBlockingPossible(with: tap) else {
            dropTap()
            state.axTrusted = false
            onAccessLost()
            hud.show("Can't lock without Accessibility access", symbol: "exclamationmark.triangle.fill")
            return
        }
        let categories = state.activeCategories
        if categories.isEmpty {
            hud.show("Nothing selected to lock", symbol: "exclamationmark.triangle.fill")
            return
        }
        if IsSecureEventInputEnabled() {
            hud.show("Can't lock while a password field is active", symbol: "exclamationmark.triangle.fill")
            return
        }

        policy.active = categories
        policy.isLocked = true
        session.lock(at: Date(), requireTouchID: state.unlockWithTouchID)
        face = state.unlockWithFace ? OwnerFace.load() : nil
        state.photosWhileLocked = 0
        camera.prune()

        if categories.contains(.pointer) {
            lockPoint = CGEvent(source: nil)?.location ?? .zero
            CGAssociateMouseAndMouseCursorPosition(0)
        }
        IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Stillhands input lock" as CFString,
            &sleepAssertion
        )
        if state.autoUnlockMinutes > 0 {
            let seconds = TimeInterval(state.autoUnlockMinutes * 60)
            state.autoUnlockAt = Date().addingTimeInterval(seconds)
            let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
                guard let self else { return }
                perform(session.handle(.safetyTimer))
            }
            RunLoop.main.add(timer, forMode: .common)
            autoUnlockTimer = timer
        }
        if state.blackOut { cover.show() }

        state.isLocked = true
        hud.show("Input locked", symbol: "lock.fill")
    }

    private func unlock(message: String) {
        touchID.cancel()
        faceCheck.cancel()
        face = nil
        showsBlinkPrompt = false
        policy.isLocked = false
        policy.active = []

        CGAssociateMouseAndMouseCursorPosition(1)
        if sleepAssertion != 0 {
            IOPMAssertionRelease(sleepAssertion)
            sleepAssertion = 0
        }
        autoUnlockTimer?.invalidate()
        autoUnlockTimer = nil
        state.autoUnlockAt = nil
        cover.hide()

        state.isLocked = false
        dropOwnPhotos()
        let needsReading = session.photos.contains { $0.subject != nil }
        hud.show(message, symbol: "lock.open.fill", duration: needsReading ? 4 : 1.2)
    }
}
