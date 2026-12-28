import StillhandsCore
import SwiftUI

struct FaceSetupView: View {
    @ObservedObject var setup: FaceSetup

    var body: some View {
        VStack(spacing: 14) {
            Text("Unlock with face").font(.headline)
            content
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
        .frame(width: 300)
    }

    @ViewBuilder private var content: some View {
        switch setup.stage {
        case .consent:
            Text("Face unlock needs a one-time \(FaceModelStore.downloadSize) download from GitHub. Nothing is uploaded.")
            Text(FaceSetup.caveat).font(.caption).foregroundStyle(.secondary)
            buttons("Download", action: setup.startDownload)
        case let .downloading(progress):
            ProgressView(value: progress)
            Text(progress < 1 ? "Downloading the face model…" : "Installing…").font(.caption).foregroundStyle(.secondary)
            buttons()
        case .cameraDenied:
            Text("Face unlock needs the camera. Allow Stillhands under Camera in System Settings.")
            buttons("Open System Settings", action: PrivacyPane.camera.open)
        case let .enrolling(progress):
            camera
            Text("Look at the camera")
            ProgressView(value: progress)
            buttons()
        case let .trying(recognized):
            camera
            Text(recognized ? "Now blink \(FaceAttempt.blinksNeeded) times quickly" : "Hold still…")
            buttons()
        case let .failed(message, _):
            Text(message)
            buttons("Try Again", action: setup.retry)
        case nil:
            EmptyView()
        }
    }

    private var camera: some View {
        ZStack {
            Color.black
            if let preview = setup.preview {
                Image(decorative: preview, scale: 1).resizable().scaledToFill()
            }
        }
        .frame(width: 180, height: 180)
        .clipShape(Circle())
    }

    private func buttons(_ primary: String? = nil, action: @escaping () -> Void = {}) -> some View {
        HStack {
            Spacer()
            Button("Cancel", action: setup.cancel).keyboardShortcut(.cancelAction)
            if let primary {
                Button(primary, action: action).keyboardShortcut(.defaultAction)
            }
        }
    }
}
