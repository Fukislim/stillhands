import StillhandsCore
import SwiftUI

struct FaceSetupView: View {
    @ObservedObject var setup: FaceSetup
    @State private var stage: FaceSetup.Stage

    init(setup: FaceSetup) {
        self.setup = setup
        _stage = State(initialValue: setup.stage ?? .consent)
    }

    var body: some View {
        FaceSetupPage(stage: stage, preview: setup.preview, close: setup.cancel, download: setup.startDownload, retry: setup.retry)
            .onReceive(setup.$stage.compactMap { $0 }) { stage = $0 }
    }
}

struct FaceSetupPage: View {
    let stage: FaceSetup.Stage
    var preview: CGImage?
    var close: () -> Void = {}
    var download: () -> Void = {}
    var retry: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            FaceRing(progress: ring, finished: stage == .done) { picture }
            BlinkMarks(count: blinks ?? 0)
                .opacity(blinks == nil ? 0 : 1)
                .padding(.top, 14)
            Text(title)
                .font(.title2.weight(.semibold))
                .padding(.top, 12)
            Text(message)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            Spacer(minLength: 12)
            if stage == .consent {
                Text(FaceSetup.caveat)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 14)
            }
            buttons
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(width: 340, height: 470)
        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.75), value: stage)
    }

    private var title: String {
        switch stage {
        case .consent: "Unlock with Your Face"
        case .downloading: "Getting Ready"
        case .cameraDenied: "Camera Access Needed"
        case .enrolling: "Look at the Camera"
        case .recognizing: "Hold Still"
        case .blinking: "Blink \(FaceAttempt.blinksNeeded) Times Quickly"
        case .done: "You\u{2019}re All Set"
        case .failed: "Let\u{2019}s Try Again"
        }
    }

    private var message: String {
        switch stage {
        case .consent: "This needs a one-time \(FaceModelStore.downloadSize) download from GitHub. Nothing is uploaded, and your face stays on this Mac."
        case let .downloading(progress): progress < 1 ? "Downloading the face model\u{2026}" : "Installing the face model\u{2026}"
        case .cameraDenied: "Allow Stillhands under Camera in System Settings, then turn this on again."
        case .enrolling: "Keep your face in the circle."
        case .recognizing: "Checking that it recognises you."
        case let .blinking(count): count == 0 ? "One after another, without a pause." : "\(count) of \(FaceAttempt.blinksNeeded). Keep going."
        case .done: FaceSetup.gesture
        case let .failed(message, _): message
        }
    }

    private var ring: Double {
        switch stage {
        case let .downloading(progress), let .enrolling(progress): progress
        case .recognizing, .blinking, .done: 1
        case .consent, .cameraDenied, .failed: 0
        }
    }

    private var blinks: Int? {
        switch stage {
        case let .blinking(count): count
        case .done: FaceAttempt.blinksNeeded
        default: nil
        }
    }

    @ViewBuilder private var picture: some View {
        switch stage {
        case .consent: symbol("face.smiling")
        case .downloading: symbol("arrow.down")
        case .cameraDenied: symbol("video.slash.fill")
        case .failed: symbol("arrow.clockwise")
        case .enrolling, .recognizing, .blinking, .done:
            if let preview {
                Image(decorative: preview, scale: 1).resizable().scaledToFill()
            } else {
                symbol("person.fill")
            }
        }
    }

    private func symbol(_ name: String) -> some View {
        ZStack {
            LinearGradient(colors: [Color.accentColor.opacity(0.75), Color.accentColor], startPoint: .top, endPoint: .bottom)
            Image(systemName: name)
                .font(.system(size: 72, weight: .light))
                .foregroundStyle(.white)
        }
        .accessibilityHidden(true)
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            if stage != .done {
                WideButton("Cancel", action: close).keyboardShortcut(.cancelAction)
            }
            switch stage {
            case .consent: WideButton("Download", action: download).keyboardShortcut(.defaultAction)
            case .cameraDenied: WideButton("Open Settings", action: PrivacyPane.camera.open).keyboardShortcut(.defaultAction)
            case .failed: WideButton("Try Again", action: retry).keyboardShortcut(.defaultAction)
            case .done: WideButton("Done", action: close).keyboardShortcut(.defaultAction)
            case .downloading, .enrolling, .recognizing, .blinking: EmptyView()
            }
        }
        .controlSize(.large)
    }
}

private struct WideButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
    }
}

private struct FaceRing<Picture: View>: View {
    let progress: Double
    let finished: Bool
    @ViewBuilder let picture: Picture

    private var color: Color { finished ? .green : .accentColor }

    var body: some View {
        picture
            .frame(width: 176, height: 176)
            .clipShape(Circle())
            .overlay {
                Circle().inset(by: -9).stroke(Color.primary.opacity(0.1), lineWidth: 6)
                Circle().inset(by: -9)
                    .trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: color.opacity(0.5), radius: progress >= 1 ? 8 : 0)
            }
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "checkmark")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(.green))
                    .scaleEffect(finished ? 1 : 0.01)
                    .opacity(finished ? 1 : 0)
            }
            .padding(12)
    }
}

private struct BlinkMarks: View {
    let count: Int

    var body: some View {
        HStack(spacing: 12) {
            ForEach(0..<FaceAttempt.blinksNeeded, id: \.self) { index in
                let filled = index < count
                Image(systemName: "eye.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(filled ? Color.white : Color.secondary)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(filled ? Color.accentColor : Color.primary.opacity(0.1)))
                    .scaleEffect(filled ? 1 : 0.88)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(count) of \(FaceAttempt.blinksNeeded) blinks")
    }
}
