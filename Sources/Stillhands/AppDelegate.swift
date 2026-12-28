import AppKit
import ApplicationServices
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var state: AppState!
    private var blocker: InputBlocker!
    private var settings: SettingsWindow!
    private var menuBar: MenuBar!
    private var permissionTimer: Timer?
    private var photoAccess: AnyCancellable?
    private var faceAccess: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        state = AppState(store: .standard)
        let feed = CameraFeed()
        let camera = TouchCamera(feed: feed)
        camera.prune()
        blocker = InputBlocker(state: state, hud: HUD(), cover: ScreenCover(), camera: camera, faceCheck: FaceCheck(feed: feed))
        let faceSetup = FaceSetup(state: state, feed: feed)
        if !faceSetup.isReady { state.unlockWithFace = false }
        settings = SettingsWindow(state: state, faceSetup: faceSetup)
        menuBar = MenuBar(state: state, actions: MenuBar.Actions(
            lock: { [blocker] in blocker?.lock() },
            unlock: { [blocker] in blocker?.requestUnlock() },
            openSettings: { [settings] in settings?.show() },
            toggleFace: { [state, settings] in
                guard let state, let settings else { return }
                if state.unlockWithFace {
                    state.unlockWithFace = false
                } else if faceSetup.isReady {
                    state.unlockWithFace = true
                } else {
                    settings.show()
                    faceSetup.begin()
                }
            }
        ))
        menuBar.install()
        photoAccess = state.$photoOnTouch.filter { $0 }.sink { [weak self] _ in
            CameraFeed.requestAccess { granted in
                guard !granted else { return }
                self?.state.photoOnTouch = false
                PrivacyPane.camera.open()
            }
        }
        faceAccess = state.$unlockWithFace.filter { $0 }.sink { [weak self] _ in
            CameraFeed.requestAccess { self?.state.cameraAllowed = $0 }
        }

        if AXIsProcessTrusted() {
            state.axTrusted = true
            blocker.start()
        } else {
            let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
            permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
                guard AXIsProcessTrusted(), let self else { return }
                timer.invalidate()
                state.axTrusted = true
                blocker.start()
            }
        }

        if !state.didOnboard {
            state.seenVersion = AppState.version
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.settings.show()
                self?.state.didOnboard = true
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        blocker?.stop()
    }
}
