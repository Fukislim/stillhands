# Plan for unlocking with your face

Branch `feat/face-unlock`, one pull request. Delete finished items as they land and remove this file before the pull request merges.

## Goal

Add an optional extra way to unlock. With **Unlock with face** on, touching the locked Mac turns on the webcam. If it recognises the enrolled owner, a banner asks them to blink three times, and that unlocks. Everything that works today keeps working exactly as it does: the shortcut, Require Touch ID, the safety timer.

Face unlock is an addition and never a requirement. If the camera, the model or the face template is missing, nothing happens on touch and the shortcut works as before.

The README must be honest about two things. A video of the owner can fool it. And turning it on triggers one download.

## Hard rules

1. **Clean room.** [RecognizeMe](https://github.com/RyoShiori/RecognizeMe) is GPL-3.0 and Stillhands is MIT. Do not open, read or copy any `.swift`, `.py` or `.sh` file from that repository. This plan was written from its README, licence files and file listing only. Take no models, sounds, animations or strings from it: its two models are non-commercial research licences and its animations belong to Apple.
2. **No private API.** Vision has private faceprint symbols. Use only public Vision, AVFoundation and Core ML API.
3. **One network request, started by the user.** The only connection the app ever makes is the model download described in step 4. No update checks, no telemetry, no retries in the background.
4. **macOS 13, universal binary.** Guard newer API with `#available`. `make check` builds with warnings as errors, so use no deprecated API.
5. **No "Face ID".** That is Apple's trademark. Write "Unlock with face" in controls and "face unlock" in prose. Do not use the SF Symbol `faceid`. Use `face.smiling` for the setting and `eye` for the blink prompt.
6. Repo rules apply: no explanatory comments, test-first for logic, `make check` stays offline, lowercase Conventional Commits, no push and no GitHub release without the owner's word.

## Facts measured on 2026-12-21

- The macOS 27 SDK has no public face identity API. Public Vision offers face rectangles, landmarks and capture quality only.
- `MLModel.compileModel(at:)` as an async call exists from macOS 13.0. The synchronous one is deprecated.
- The repository is public, so release assets download without sign-in.
- Model: SFace (MobileFaceNet backbone) from OpenCV Zoo, file `face_recognition_sface_2021dec.onnx`, 38,696,353 bytes, SHA-256 `0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79`, from `https://huggingface.co/opencv/face_recognition_sface/resolve/main/face_recognition_sface_2021dec.onnx`. Its directory in `opencv/opencv_zoo` is licensed Apache-2.0 and names the model's author as contributor. The author's own repository `zhongyy/SFace` has no licence, so use the OpenCV Zoo copy only.
- Input `[1, 3, 112, 112]`, RGB, raw 0 to 255 values. The first two graph nodes (`Sub`, `Mul`) normalise inside the model. Output `fc1`, `[1, 128]`, not L2-normalised.
- OpenCV's `face_recognize.cpp` preprocesses with `blobFromImage(aligned, 1, Size(112, 112), Scalar(0, 0, 0), swapRB = true, crop = false)` and aligns with a similarity transform onto these five points in the 112 × 112 crop: `(38.2946, 51.6963)`, `(73.5318, 51.5014)`, `(56.0252, 71.7366)`, `(41.5493, 92.3655)`, `(70.7299, 92.2041)`. Order: image-left eye, image-right eye, nose tip, image-left mouth corner, image-right mouth corner.
- OpenCV's tutorial reports 99.60% on LFW with cosine threshold 0.363, using OpenCV's own face detector for alignment. Ours uses Vision landmarks, so the threshold is measured again in step 3.
- Conversion to Core ML works with Python 3.12.13, `coremltools==9.0`, `torch==2.15.0`, `onnx==1.24.0`, `onnx2torch==1.5.15`, `onnxruntime==1.32.0`, `numpy==2.5.5`. Newer torch has no `torch.jit.trace`, so pin these. Path: `onnx.load` → `onnx2torch.convert(...).eval()` → `torch.jit.trace` → `coremltools.convert(..., minimum_deployment_target=ct.target.macOS13, compute_precision=ct.precision.FLOAT16)`.
- The fp16 result is 18 MB, matches onnxruntime with cosine 0.999995 on random input, and runs in 1.2 ms per inference on an M5.
- Today the release zip is 0.8 MB.

Not verified: whether Vision's eye landmarks follow a blink well enough (step 3 gate), real accuracy with Vision alignment (step 3 gate), which dataset the SFace weights were trained on, behaviour on Intel Macs and on macOS 13 to 26.

## Decisions

- **D1. Face unlock is an extra path.** A new setting `unlockWithFace: Bool`, default off, independent of Require Touch ID. `LockSession` keeps `requireTouchID`. Reason: the owner asked for an option that changes nothing for people who leave it off, and that falls back to today's behaviour when the camera is unavailable.
- **D2. A touch starts the check, three quick blinks confirm it.** No shortcut needed. Reason: the owner asked for it. The blinks do two jobs. They stop a still photo, and they are a deliberate gesture, so sitting in front of the locked Mac (toddler on the lap) does not unlock by itself.
- **D3. Face and Touch ID run side by side.** With Require Touch ID on, the shortcut opens the Touch ID prompt as today and also starts a face check. Whichever succeeds first unlocks.
- **D4. The model is downloaded once, on demand,** from a GitHub release of this repository, checked against a SHA-256 compiled into the app. Reason: the app stays 0.8 MB for everyone who never turns this on. Cost: the README's "no network access" becomes "one download that you start".
- **D5. fp16 only.** With the download on demand, the 9 MB int8 variant is not worth an accuracy question.
- **D6. The face template is a file,** `~/Library/Application Support/Stillhands/face.json`, mode `0600` in a `0700` folder, excluded from backups. Reason: release builds are ad-hoc signed, so every update would raise a Keychain password prompt, and a prompt while the keyboard is locked cannot be answered.
- **D7. Nothing is shown until the owner is recognised.** A stranger's touch turns the camera light on for a few seconds and nothing else. The blink prompt appears only after recognition.
- **D8. Attempts are paced and capped per lock.** Reason: a child hammering the keyboard must not keep the camera on for half an hour, and a video replay must not get unlimited tries.
- **D9. The black-out cover stays up during a face check.** Lifting it on every touch would defeat black-out. In a dark room the owner uses the shortcut.
- **D10. One enrolled face, frontal only.** No alternates, no pose buckets, no template evolution. "Set up again" covers new glasses or a beard.
- **D11. Camera choice stays as `TouchCamera` has it.** Enrollment proves the chosen camera works.
- **D12. One shared camera session.** A single touch can now start both a photo and a face check, so both read frames from one `CameraFeed`.

## Behaviour

| Event while locked | Unlock with face off | Unlock with face on |
|---|---|---|
| Touch (a blocked key, click or pointer move) | photo if Photo when touched is on | same, plus a face attempt if the pacer allows |
| Shortcut, Require Touch ID off | unlocks | unlocks, cancels a running attempt |
| Shortcut, Require Touch ID on | Touch ID prompt | Touch ID prompt, plus a face attempt if the pacer allows |
| Camera, permission, model or template missing | n/a | no attempt starts, everything else as in the left column |

A face attempt:

1. **Looking**, up to 4 s. Each frame gives "no usable face" or a similarity and an eye openness. Three consecutive frames with similarity ≥ threshold move to step 2. Otherwise the attempt ends silently and the camera stops.
2. **Challenge**, up to 5 s. The HUD shows "Blink 3 times" and stays until the attempt ends. Three blinks whose first start and last end lie within 2.5 s unlock. Otherwise the HUD hides and the attempt ends.
3. During the challenge the face must stay the owner's. Frames with eyes open are checked against the threshold. Frames with eyes closed or half closed are exempt. Three consecutive mismatching open-eye frames, or 0.7 s without a usable face, end the attempt.

On a face unlock the banner reports only the touches counted before the successful attempt began, so the owner's own touch is not reported as "touched once while locked".

## Constants

Starting values. Step 3 calibrates the ones marked with \*.

| Name | Value |
|---|---|
| Looking timeout | 4 s |
| Matching frames to be recognised | 3 consecutive |
| Challenge timeout | 5 s |
| Blinks needed | 3, within 2.5 s |
| Eye openness | mean over both eyes of landmark height ÷ width |
| Baseline openness | highest openness in the last 1 s |
| Eyes closed\* | openness < 0.5 × baseline |
| Eyes open again\* | openness > 0.75 × baseline |
| A blink\* | closed for 60 to 600 ms, then open again |
| Pacer | an attempt may start if none is running and the previous one started ≥ 12 s ago, at most 20 per lock |
| Quality gate | the largest face in the frame is used; skip the frame if its box is narrower than 15% of the frame width, or if roll or yaw exceeds 20° |
| Enrollment samples | 5 embeddings, at least 0.3 s apart |
| Enrollment timeout | 30 s |
| Core ML compute units | `.cpuOnly` |
| Template model id | `sface-2021dec` |
| Match threshold\* | set in step 3 |
| Model asset | `https://github.com/fukislim/stillhands/releases/download/face-model-1/FaceModel.mlpackage.zip` |

## Steps

Commit after each step. Run `make check` before each commit.

### 0. Set up

- Copy `.env` from the main checkout `/Users/thijs/REPOS/stillhands` into this worktree.
- `git fetch`, check `git log HEAD..origin/main`, rebase if needed.

### 1. Model build script

- Add `scripts/convert-face-model.py` with PEP 723 inline dependencies pinned to the versions above, run through `uv run`. It downloads the ONNX file into a temp folder, checks its SHA-256, converts to fp16, and writes `dist/FaceModel.mlpackage.zip` with `ditto -c -k --keepParent`. It prints the zip's SHA-256 and size.
- Declare the input as `ct.ImageType(name="face", shape=(1, 3, 112, 112), color_layout=ct.colorlayout.RGB, scale=1.0)` and the output as `embedding`, so Swift passes a `CVPixelBuffer`. The spike used `TensorType`. The script must assert cosine ≥ 0.999 against onnxruntime on the same random image and fail otherwise.
- Add `make model`. `make check` does not depend on it.
- Add `Resources/FaceModel-LICENSE.txt`: the Apache-2.0 text from the OpenCV Zoo directory, preceded by three lines with the source URL, its SHA-256, and the statement that the file was converted to Core ML at half precision. `scripts/build-app.sh` copies it into `Contents/Resources`, and the release asset includes it next to the zip.
- For local work, compile the model by hand into `~/Library/Application Support/Stillhands/FaceModel.mlmodelc`. The release in step 4 comes later.

### 2. Pure logic in `StillhandsCore`, test-first

All of it table-tested with synthetic input. No camera, no model.

- `FaceTemplate: Codable, Equatable, Sendable` with `modelID` and `embeddings: [[Float]]`, plus `similarity(to: [Float]) -> Float` returning the highest cosine similarity. Cosine similarity normalises both vectors. Empty or zero vectors give 0.
- `FaceAlignment.transform(from: [CGPoint]) -> CGAffineTransform`: least-squares similarity transform (rotation, uniform scale, translation, no reflection) from five points onto the template points. Tests: identity, translation, scale 2, rotation 30°, five noisy points.
- `FaceAttempt`: the state machine from "Behaviour". Input per frame: a time and either `.noFace` or `.face(similarity:openness:)`. Output: `.looking`, `.recognized` (returned once, to show the prompt), `.verified`, `.ended`. It owns the match streak, the blink detection and both timeouts. Tests cover: recognised then three blinks; two blinks only; three blinks spread over 4 s; a mismatching open-eye face during the challenge; a face lost for 1 s; a closed-eye frame with low similarity being exempt; a stranger never reaching the challenge.
- `AttemptPacer`: `mutating func mayStart(at: Date) -> Bool` with the gap and the cap. Reset on lock.
- `LockSession`: new event `.faceVerified`, which unlocks from `.locked` and `.verifying` and does nothing when unlocked. New `mutating func faceAttemptStarted()` that remembers the touch count from before the current burst; the unlock message after `.faceVerified` uses that count. Extend `LockSessionTests`: face unlock from both phases, face result after unlock ignored, stale Touch ID result after a face unlock ignored, and the touch-count rule.

### 3. Engine, measurement and two gates

- `Sources/Stillhands/CameraFeed.swift`: one `AVCaptureSession` shared by all users. `subscribe(_ onFrame:) -> Token` starts the session with the first subscriber, `unsubscribe(_:)` stops it with the last. Move session setup, device choice and the authorisation guard out of `TouchCamera`, which becomes a subscriber with unchanged behaviour (1 s warm-up, 10 s give-up). Make this refactor its own commit.
- `Sources/Stillhands/FaceEngine.swift`: loads the compiled model from Application Support, `nil` if that fails. `read(_ frame: CVPixelBuffer) -> FaceReading?` returns the embedding and the eye openness for every usable frame (the embedding costs about 1 ms, so there is no reason to skip it):
  1. `VNDetectFaceLandmarksRequest`, largest face, quality gate.
  2. Five points in pixel coordinates with a top-left origin (Vision's origin is bottom-left). Eyes: `leftPupil` and `rightPupil`, sorted by x. Mouth corners: the points of `outerLips` with the lowest and highest x. Nose tip: start with the centroid of the `nose` region.
  3. `FaceAlignment.transform`, warp with Core Image, render 112 × 112 BGRA, predict.
  4. Eye openness from the `leftEye` and `rightEye` regions.
- `Sources/Stillhands/FaceEval.swift`, wired in `main.swift` like `--render-docs`:
  - `--face-eval <lfw-dir> <pairs.txt>`: cosine similarity per pair. Prints the share of images with a face found, then TAR and FAR for thresholds 0.20 to 0.60 in steps of 0.01.
  - `--face-blink-test`: opens the camera for 30 s, prints openness and each detected blink with its duration, and the processed frames per second.
- **Gate A, recognition.** Measure on LFW (250 × 250 JPEGs in `<lfw-dir>/<name>/<name>_0001.jpg`, standard `pairs.txt` with 6,000 pairs). Keep it in the scratchpad, never commit it, delete it afterwards. Base threshold: the lowest with FAR ≤ 0.1% (at most 3 false accepts in 3,000 impostor pairs). Because face is now the only proof of identity, the shipped threshold is the base plus 0.05. Pass if a face is found in ≥ 99% of images and TAR at the shipped threshold is ≥ 90%. These bars are a proposal, not an industry standard. If it fails, try at most two other nose-tip mappings (`noseCrest` last point; midpoint between the `nose` centroid and that point). If it still fails, stop and report the table to the owner.
- **Gate B, blinks.** With the owner at the camera, using `--face-blink-test`:
  1. ten tries of three deliberate quick blinks, with glasses and without: at least nine counted as exactly three;
  2. ten seconds of deliberately not blinking: zero blinks counted;
  3. at least 15 processed frames per second.

  Tune the starred constants until this passes. If it cannot pass, stop and ask the owner. The fallback to offer is face recognition after the shortcut, without blinks.
- Record both result tables in the pull request description and a one-line summary in the README.

### 4. Model download

- **Stop and ask the owner** before creating the release. Command to propose:
  `gh release create face-model-1 dist/FaceModel.mlpackage.zip Resources/FaceModel-LICENSE.txt --latest=false --title "Face model 1" --notes "SFace from OpenCV Zoo (Apache-2.0), converted to Core ML. Downloaded by Stillhands when Unlock with face is turned on."`
- In the same commit, create `TEARDOWN.md` with this release and how to remove it (`gh release delete face-model-1 --cleanup-tag`).
- `Sources/Stillhands/FaceModelStore.swift` with the asset URL and its SHA-256 as constants:
  1. download with an ephemeral `URLSession` (no cookies, no cache), reporting progress;
  2. check the SHA-256 with CryptoKit, delete the file and fail on a mismatch;
  3. unzip into a temp folder with `/usr/bin/ditto -x -k`;
  4. `try await MLModel.compileModel(at:)`;
  5. load it and run it once on a grey 112 × 112 buffer, fail unless the output has 128 finite values;
  6. move it to `~/Library/Application Support/Stillhands/FaceModel.mlmodelc` and clean up the temp files.
- `isInstalled`, `remove()`. Failures surface as one line of text in the setup sheet. Nothing retries by itself.
- Bumping the model later means a new tag `face-model-2`, a new URL and hash, and a new `modelID`, which makes old templates invalid and asks for a new setup.

### 5. Face unlock at runtime

- `Sources/Stillhands/FaceUnlock.swift`: `prepare() -> Bool` loads the template and the model into memory, called from `InputBlocker.lock()` when the setting is on. `start(onRecognized:onVerified:onEnded:)` subscribes to `CameraFeed`, feeds `FaceAttempt`, and calls back on the main queue. `cancel()` stops silently.
- `InputBlocker`:
  - `noteTouch()` also starts an attempt when the setting is on, `prepare()` succeeded and the pacer allows it. It calls `session.faceAttemptStarted()` first.
  - `perform(.verify)` (the Touch ID path) also tries to start an attempt.
  - `onRecognized` shows the HUD "Blink 3 times" with `eye`. `onEnded` hides it. `onVerified` runs `perform(session.handle(.faceVerified))`.
  - `unlock(message:)` cancels the attempt as it cancels Touch ID.
- `HUD.show` gets an optional duration so the blink prompt can stay up, plus `hide()`.
- `AppState`: `@Published var unlockWithFace: Bool`, default false, stored under `unlockWithFace`.
- `Resources/Info.plist`, `NSCameraUsageDescription`: "Stillhands uses the camera for two optional features: a photo when someone touches your locked Mac, and recognising your face to unlock. Images stay on your Mac."

### 6. Setup, settings and menu

- `FaceStore`: `load() -> FaceTemplate?` (nil if missing, unreadable or for another `modelID`), `save(_:)`, `delete()`. Folder `0700`, file `0600`, excluded from backups, reusing the approach in `TouchCamera.prepareFolder`.
- Turning the setting on when the model or the template is missing opens a setup sheet in the Settings window, with these stages:
  1. **Consent.** "Face unlock needs a one-time 18 MB download from GitHub. Nothing is uploaded." Buttons Download and Cancel. Skipped if the model is installed.
  2. **Download** with a progress bar.
  3. **Camera access**, requested here. If denied, explain and offer the Camera privacy pane.
  4. **Enroll.** Round live preview, "Look at the camera", collect 5 embeddings.
  5. **Try it.** "Now blink 3 times". Run a real `FaceAttempt` against the new template. Save the template only when it verifies. On timeout: "That didn't work. More light helps, and blink quickly." with Try Again and Cancel.

  Cancelling at any stage leaves the setting off. A downloaded model stays.
- Settings, Shortcut section, under Require Touch ID: switch "Unlock with face" with `face.smiling`. When on, a caption "Touch your Mac, look at the camera, blink 3 times. A video of you can fool this." and the buttons "Set Up Again" and "Remove Face Data". Removing deletes the template and the model and turns the setting off.
- If the setting is on but camera permission is missing, show "Camera access is off, so face unlock is paused." with a button to the privacy pane. Do not switch the setting off.
- Menu: toggle "Unlock with Face" under "Require Touch ID". If setup is still needed, it opens Settings and starts the sheet.
- All of these are disabled while locked.
- Camera frames live in memory only. Face unlock writes nothing but the template and the model.

### 7. Docs and packaging

- README:
  - Use and Settings table: the new option and the gesture.
  - A paragraph under Security & privacy that states the network exception in plain words: Stillhands makes no network connection, except one download that you start by turning on Unlock with face. It fetches the face model (18 MB) from this repository's GitHub releases, checks it against a SHA-256 built into the app, and stores it in `~/Library/Application Support/Stillhands`. Nothing is uploaded. Remove Face Data deletes the model and your face template.
  - Reword the existing "Nothing leaves your Mac. No network access" bullet so it does not contradict that.
  - Known limits: a video of you, or a photo with the eyes cut out, can fool it; close relatives may be accepted; bad light and black-out make it fail, and the shortcut always works; turn it off when you will sit in front of the locked Mac for long, since natural blinking can very rarely look like the gesture; camera permission is asked again after each update.
  - Build from source: `make model`. License: SFace, Apache-2.0, OpenCV Zoo, converted to Core ML.
- `CHANGELOG.md` under Unreleased.
- `scripts/make-cask.sh`: add `~/Library/Application Support/Stillhands` to `zap trash:`.
- `make docs` to re-render the screenshots.
- Do not bump the version. That happens at release time.

## Acceptance

1. `make check` and `make app` pass.
2. Gates A and B passed and their tables are in the pull request description.
3. With the setting off, behaviour is identical to `main`: no camera use beyond Photo when touched, no network request. Check with the setting never turned on, on a fresh defaults domain.
4. On this MacBook, with the installed `dist/Stillhands.app`:
   - first setup downloads, enrolls and verifies; a wrong hash (edit the constant in a debug build) refuses to install;
   - offline setup shows an error and leaves the setting off;
   - lock, touch the trackpad, look, blink three times: unlocks within about 4 s, and the banner does not count the owner's touch;
   - lock, touch, look, do not blink: stays locked, camera light goes off within 9 s;
   - another person, or a photo of the owner, in front of the camera: stays locked;
   - five minutes watching the screen while locked, touching every 15 s, blinking naturally: zero unlocks;
   - Require Touch ID on, press the shortcut: Touch ID unlocks, and so does the blink gesture;
   - revoke camera permission with `tccutil reset Camera io.github.fukislim.stillhands`: touches do nothing, the shortcut unlocks as before;
   - the safety timer fires during an attempt: unlocks, camera stops;
   - Photo when touched and a face attempt on the same touch both work.
5. The owner tries it in dim light and with glasses on and off, and reports how often it fails.

## Risks to raise with the owner

- **Weaker than the shortcut.** With face unlock on, a video of the owner blinking unlocks without knowing the shortcut. Someone who set Require Touch ID for security lowers the bar by turning this on. The caption and the README say so.
- **Blink detection is unproven.** Vision's eye landmarks may be too coarse at webcam resolution or behind glasses. Gate B decides.
- **Accidental unlock** while sitting in front of the locked Mac. The estimate for three natural blinks within 2.5 s is low, and acceptance item 4 measures it.
- **Camera light on every touch**, for up to 4 s, at most every 12 s, at most 20 times per lock.
- **A hosted file to keep alive.** If the release is deleted, new setups fail. Existing installs keep working.
- **First outbound connection** in an app that holds Accessibility access. Tools like Little Snitch will show it.
- Intel and macOS 13 to 26 are untested. The CI runner is arm64 on macOS 15.
- Training data of the SFace weights is unverified. The licence on the weights is Apache-2.0, but public face datasets are often scraped.

## Estimate

About 1,100 new lines including tests, on a codebase of 2,200. This is an estimate.
