import AppKit
import Carbon
import Combine
import IOKit.pwr_mgt
import StillhandsCore

final class InputBlocker {
    private let state: AppState
    private let hud: HUD
    private let cover: ScreenCover
    private let camera: TouchCamera
    private let touchID = TouchID()
    private var session = LockSession()
    private var policy: EventPolicy
    private var tap: CFMachPort?
    private var lockPoint = CGPoint.zero
    private var sleepAssertion: IOPMAssertionID = 0
    private var autoUnlockTimer: Timer?
    private var bag: Set<AnyCancellable> = []

    init(state: AppState, hud: HUD, cover: ScreenCover, camera: TouchCamera) {
        self.state = state
        self.hud = hud
        self.cover = cover
        self.camera = camera
        policy = EventPolicy(shortcut: state.shortcut)
        camera.onSaved = { [weak self] in self?.photoSaved(takenAt: $0) }
        state.$shortcut.sink { [weak self] in self?.policy.shortcut = $0 }.store(in: &bag)
        state.$isRecording.sink { [weak self] in self?.policy.isRecording = $0 }.store(in: &bag)
    }

    private static let kinds: [StillhandsCore.EventKind: [NSEvent.EventType]] = [
        .click: [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp],
        .pointerMove: [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged],
        .scroll: [.scrollWheel],
        .gesture: [.rotate, .beginGesture, .endGesture, .gesture, .magnify, .swipe, .smartMagnify, .pressure],
    ]

    private static let eventMask: CGEventMask = ([.keyDown, .keyUp, .systemDefined] + kinds.values.joined())
        .reduce(0) { $0 | (1 << $1.rawValue) }

    func start() {
        guard tap == nil else { return }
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
            return
        }
        self.tap = tap
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        state.tapError = nil
    }

    func stop() {
        perform(session.handle(.quit))
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        tap = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        switch policy.decide(Self.kind(of: type, event)) {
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
        case .systemDefined: return .systemDefined(subtype: NSEvent(cgEvent: event)?.subtype.rawValue ?? 0)
        case let t: return kinds.first { $0.value.contains { $0 == t } }?.key ?? .other
        }
    }

    private func noteTouch() {
        if session.touch(at: Date()) && state.photoOnTouch { camera.snap() }
    }

    private func photoSaved(takenAt: Date) {
        session.photoSaved(takenAt: takenAt)
        state.photosWhileLocked = session.savedPhotos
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
        case .stillLocked:
            if state.blackOut { cover.show() }
            hud.show("Still locked", symbol: "lock.fill")
        case let .unlock(message):
            unlock(message: message)
        }
    }

    func lock() {
        guard tap != nil, session.phase == .unlocked else { return }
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
        hud.show(message, symbol: "lock.open.fill")
    }
}
