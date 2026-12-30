import Foundation

public enum InputCategory: String, CaseIterable, Codable, Sendable {
    case keyboard, clicks, pointer
}

public enum EventKind: Hashable, Sendable {
    case keyDown(keyCode: UInt16, flags: UInt64, autorepeat: Bool)
    case keyUp(keyCode: UInt16)
    case modifiers(flags: UInt64)
    case systemDefined(subtype: Int16)
    case pointerMove
    case click
    case scroll
    case gesture
    case other
}

public enum Decision: Equatable, Sendable {
    case pass, swallow, toggle, block, blockAndWarp
}

public struct EventPolicy: Sendable {
    public static let mediaKeySubtype: Int16 = 8
    public static let wrongShortcutDelay: TimeInterval = 2

    public var shortcut: Shortcut
    public var isLocked = false
    public var active: Set<InputCategory> = []
    public var isRecording = false
    var swallowKeyUp: UInt16?
    private static let modifierFlags: UInt64 = 0x9E0000
    private var passedModifiers: UInt64 = 0
    private var wrongShortcutAt = -TimeInterval.infinity

    public init(shortcut: Shortcut) { self.shortcut = shortcut }

    public mutating func decide(_ event: EventKind, at now: TimeInterval) -> Decision {
        switch event {
        case let .keyDown(code, flags, autorepeat)
            where (isLocked || !isRecording) && shortcut.matches(keyCode: code, cgFlags: flags):
            if autorepeat { return .swallow }
            if isLocked && now - wrongShortcutAt < Self.wrongShortcutDelay { return .block }
            swallowKeyUp = code
            return .toggle
        case let .keyDown(code, _, autorepeat) where code == swallowKeyUp:
            if autorepeat { return .swallow }
            swallowKeyUp = nil
        case let .keyUp(code) where code == swallowKeyUp:
            swallowKeyUp = nil
            return .swallow
        default:
            break
        }

        if case let .modifiers(flags) = event { return decideModifiers(flags & Self.modifierFlags) }
        guard isLocked else { return .pass }

        switch event {
        case let .keyDown(_, flags, false) where active.contains(.keyboard) && Modifiers(cgFlags: flags).count >= Shortcut.minModifiers:
            wrongShortcutAt = now
            return .block
        case .keyDown, .keyUp:
            return active.contains(.keyboard) ? .block : .pass
        case let .systemDefined(subtype):
            return subtype == Self.mediaKeySubtype && active.contains(.keyboard) ? .block : .pass
        case .click, .scroll, .gesture:
            return active.contains(.clicks) ? .block : .pass
        case .pointerMove:
            return active.contains(.pointer) ? .blockAndWarp : .pass
        case .modifiers, .other:
            return .pass
        }
    }

    private mutating func decideModifiers(_ held: UInt64) -> Decision {
        let releasesPassed = passedModifiers & ~held != 0
        if isLocked && active.contains(.keyboard) && !releasesPassed { return .swallow }
        passedModifiers = held
        return .pass
    }
}
