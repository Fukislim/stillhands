import Foundation
import Testing
@testable import StillhandsCore

@Suite struct EventPolicyTests {
    static let shortcut = Shortcut("J", [.control, .option, .shift])
    static let shortcutDown = EventKind.keyDown(keyCode: shortcut.keyCode, flags: shortcut.modifiers.cgFlags, autorepeat: false)
    static let plainKeyDown = EventKind.keyDown(keyCode: 0x00, flags: 0, autorepeat: false)

    func locked(_ categories: Set<InputCategory>) -> EventPolicy {
        var p = EventPolicy(shortcut: Self.shortcut)
        p.isLocked = true
        p.active = categories
        return p
    }

    @Test func unlockedPassesEverything() {
        var p = EventPolicy(shortcut: Self.shortcut)
        for e: EventKind in [Self.plainKeyDown, .keyUp(keyCode: 0), .click, .scroll, .gesture, .pointerMove, .systemDefined(subtype: 8)] {
            #expect(p.decide(e, at: 0) == .pass)
        }
    }

    @Test func shortcutTogglesAndEatsItsKeyUp() {
        var p = EventPolicy(shortcut: Self.shortcut)
        #expect(p.decide(Self.shortcutDown, at: 0) == .toggle)
        #expect(p.decide(.keyUp(keyCode: Self.shortcut.keyCode), at: 0) == .swallow)
        #expect(p.decide(.keyUp(keyCode: Self.shortcut.keyCode), at: 0) == .pass)
    }

    @Test func shortcutAutorepeatIsSwallowed() {
        var p = EventPolicy(shortcut: Self.shortcut)
        let repeatDown = EventKind.keyDown(keyCode: Self.shortcut.keyCode, flags: Self.shortcut.modifiers.cgFlags, autorepeat: true)
        #expect(p.decide(repeatDown, at: 0) == .swallow)
    }

    @Test func shortcutStillWorksWhileKeyboardLocked() {
        var p = locked([.keyboard])
        #expect(p.decide(Self.shortcutDown, at: 0) == .toggle)
    }

    @Test func keyboardLock() {
        var p = locked([.keyboard])
        #expect(p.decide(Self.plainKeyDown, at: 0) == .block)
        #expect(p.decide(.keyUp(keyCode: 0), at: 0) == .block)
        #expect(p.decide(.systemDefined(subtype: 8), at: 0) == .block)
        #expect(p.decide(.systemDefined(subtype: 7), at: 0) == .pass)
        #expect(p.decide(.click, at: 0) == .pass)
        #expect(p.decide(.pointerMove, at: 0) == .pass)
    }

    @Test func withoutKeyboardCategoryKeysPass() {
        var p = locked([.clicks, .pointer])
        #expect(p.decide(Self.plainKeyDown, at: 0) == .pass)
        #expect(p.decide(.systemDefined(subtype: 8), at: 0) == .pass)
    }

    @Test func clicksLock() {
        var p = locked([.clicks])
        #expect(p.decide(.click, at: 0) == .block)
        #expect(p.decide(.scroll, at: 0) == .block)
        #expect(p.decide(.gesture, at: 0) == .block)
        #expect(p.decide(.pointerMove, at: 0) == .pass)
    }

    @Test func pointerLock() {
        var p = locked([.pointer])
        #expect(p.decide(.pointerMove, at: 0) == .blockAndWarp)
        #expect(p.decide(.click, at: 0) == .pass)
    }

    @Test func recordingLetsShortcutThrough() {
        var p = EventPolicy(shortcut: Self.shortcut)
        p.isRecording = true
        #expect(p.decide(Self.shortcutDown, at: 0) == .pass)
    }

    @Test func shortcutUnlocksEvenWhileRecording() {
        var p = locked([.keyboard])
        p.isRecording = true
        #expect(p.decide(Self.shortcutDown, at: 0) == .toggle)
    }

    static func repeated(_ code: UInt16) -> EventKind { .keyDown(keyCode: code, flags: 0, autorepeat: true) }

    static func chord(_ shortcut: Shortcut) -> EventKind {
        .keyDown(keyCode: shortcut.keyCode, flags: shortcut.modifiers.cgFlags, autorepeat: false)
    }

    @Test(arguments: [true, false])
    func holdingTheShortcutKeyAfterItsModifiersIsSwallowed(locks: Bool) {
        var p = locks ? EventPolicy(shortcut: Self.shortcut) : locked([.keyboard])
        #expect(p.decide(Self.shortcutDown, at: 0) == .toggle)
        p.isLocked = locks
        p.active = locks ? [.keyboard] : []
        #expect(p.decide(Self.repeated(Self.shortcut.keyCode), at: 0) == .swallow)
        #expect(p.decide(.keyUp(keyCode: Self.shortcut.keyCode), at: 0) == .swallow)
    }

    @Test func aLostKeyUpDoesNotEatTheNextOne() {
        var p = EventPolicy(shortcut: Self.shortcut)
        #expect(p.decide(Self.shortcutDown, at: 0) == .toggle)
        #expect(p.decide(.keyDown(keyCode: Self.shortcut.keyCode, flags: 0, autorepeat: false), at: 1) == .pass)
        #expect(p.decide(.keyUp(keyCode: Self.shortcut.keyCode), at: 1) == .pass)
    }

    @Test func sweepingTheKeyboardNeverUnlocks() {
        var p = locked(Set(InputCategory.allCases))
        var now: TimeInterval = 0
        for modifiers in Shortcut.randomModifierSets {
            for code in KeyNames.randomPool {
                now += 0.2
                #expect(p.decide(Self.chord(Shortcut(keyCode: code, modifiers: modifiers)), at: now) == .block)
            }
        }
        #expect(p.decide(Self.shortcutDown, at: now + EventPolicy.wrongShortcutDelay) == .toggle)
    }

    @Test func plainTypingDoesNotDelayTheShortcut() {
        var p = locked([.keyboard])
        #expect(p.decide(Self.plainKeyDown, at: 0) == .block)
        #expect(p.decide(Self.shortcutDown, at: 0.1) == .toggle)
    }

    @Test func otherShortcutsDelayNothingWhileTheKeyboardIsFree() {
        var p = locked([.clicks])
        #expect(p.decide(Self.chord(Shortcut("T", [.shift, .command])), at: 0) == .pass)
        #expect(p.decide(Self.shortcutDown, at: 0.1) == .toggle)
    }
}
