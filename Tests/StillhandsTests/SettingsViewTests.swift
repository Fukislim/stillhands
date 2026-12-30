import AppKit
import StillhandsCore
import SwiftUI
import Testing
@testable import Stillhands

@MainActor @Suite struct SettingsViewTests {
    static func picture(of shortcut: Shortcut, locked: Bool) -> Data? {
        let state = AppState(store: nil)
        state.shortcut = shortcut
        state.axTrusted = true
        state.isLocked = locked
        let view = SettingsView(state: state, recorder: ShortcutRecorder(state: state), faceSetup: FaceSetup(state: state, feed: CameraFeed()))
        let host = NSHostingView(rootView: view)
        host.frame.size = host.fittingSize
        host.layoutSubtreeIfNeeded()
        guard let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: image)
        return image.tiffRepresentation
    }

    @Test(arguments: [true, false])
    func revealsTheShortcutOnlyWhileUnlocked(locked: Bool) throws {
        _ = NSApplication.shared
        let one = try #require(Self.picture(of: Shortcut("J", [.control, .option, .shift]), locked: locked))
        let other = try #require(Self.picture(of: Shortcut("W", [.option, .shift, .command]), locked: locked))
        #expect((one == other) == locked)
    }
}
