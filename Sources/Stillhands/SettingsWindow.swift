import AppKit
import SwiftUI

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let state: AppState
    private let recorder: ShortcutRecorder
    private let faceSetup: FaceSetup
    private var window: NSWindow?

    init(state: AppState, faceSetup: FaceSetup) {
        self.state = state
        self.faceSetup = faceSetup
        recorder = ShortcutRecorder(state: state)
    }

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(
                state: state, recorder: recorder, faceSetup: faceSetup, openAccessibility: PrivacyPane.accessibility.open
            ))
            let w = NSWindow(contentViewController: host)
            w.title = "Stillhands Settings"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            window = w
        }
        state.launchAtLogin = LoginItem.isEnabled
        state.cameraAllowed = CameraFeed.isAuthorized
        if #available(macOS 14, *) { NSApp.activate() } else { NSApp.activate(ignoringOtherApps: true) }
        window?.makeKeyAndOrderFront(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        state.cameraAllowed = CameraFeed.isAuthorized
    }

    func windowWillClose(_ notification: Notification) {
        recorder.stop()
        faceSetup.cancel()
    }
}
