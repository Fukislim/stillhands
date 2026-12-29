import AppKit
import Combine
import SwiftUI

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let state: AppState
    private let recorder: ShortcutRecorder
    private let faceSetup: FaceSetup
    private var window: NSWindow?
    private var lockWatch: AnyCancellable?

    init(state: AppState, faceSetup: FaceSetup) {
        self.state = state
        self.faceSetup = faceSetup
        recorder = ShortcutRecorder(state: state)
        super.init()
        lockWatch = state.$isLocked.filter { $0 }.sink { [weak self] _ in self?.stopSetups() }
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

    func windowDidResignKey(_ notification: Notification) {
        recorder.stop()
    }

    func windowWillClose(_ notification: Notification) {
        stopSetups()
    }

    private func stopSetups() {
        recorder.stop()
        faceSetup.cancel()
    }
}
