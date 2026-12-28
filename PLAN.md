# Plan for unlocking with your face

Branch `feat/face-unlock`, one pull request. Remove this file before the pull request merges.

All code, tests and docs are committed. What is left needs the owner: a GitHub release, a camera and a face.

## Rules that still apply

1. **Clean room.** [RecognizeMe](https://github.com/RyoShiori/RecognizeMe) is GPL-3.0 and Stillhands is MIT. Do not open, read or copy any `.swift`, `.py` or `.sh` file from that repository. Take no models, sounds, animations or strings from it.
2. **No private API.** Only public Vision, AVFoundation and Core ML.
3. **One network request, started by the user:** the model download. No update checks, no telemetry, no background retries.
4. **No "Face ID"** in text, and no `faceid` SF Symbol.
5. No push, no merge and no GitHub release without the owner's word.

## Open

1. **Create the model release.** Ask the owner first. Upload exactly `dist/FaceModel.mlpackage.zip` from this worktree: 17,857,579 bytes, SHA-256 `b824c7be66464cceb9ec8d2799682d15de39da40723c8080820170fd98df350a`, the value of `FaceModelStore.sha256`. `make clean` deletes it, and `make model` may produce a zip with another hash; then the constant must change too. The command is in the README under Releasing.
2. **Gate B, blinks: failed on 2026-12-28.** At 30 fps, slow and very fast sets counted, but most quick blinks in between were missed or merged (single "blinks" of 265 to 399 ms against 66 to 166 ms normally). Likely cause: `BlinkDetector` needs openness above 0.75 × baseline to end a blink and below 0.5 × to start one.
   1. The owner records `.build/release/Stillhands --face-blink-test`, which saves openness per frame to `dist/blinks.csv`.
   2. Tune `BlinkDetector` on that recording, test-first. Candidate: count a blink per dip and rise instead of against fixed ratios.
   3. Pass if at least 7 of 8 sets count exactly 3, the still part counts 0, the natural part never has 3 within 2.5 s, and it runs at 15 fps or more. Repeat with and without glasses.

   If it cannot pass, ask the owner. The fallback to offer: face recognition after the shortcut, without blinks.
3. **Acceptance on this MacBook**, with `dist/Stillhands.app`:
   - With the setting never turned on, on a fresh defaults domain: no camera use beyond Photo when touched, no network request.
   - First setup downloads (after item 1), enrolls and verifies. A wrong hash (edit the constant in a debug build) refuses to install. Offline setup shows an error and leaves the setting off.
   - Lock, touch the trackpad, look, blink three times: unlocks within about 4 s, and the banner does not count the owner's touch.
   - Lock, touch, look, do not blink: stays locked, camera light off within 9 s.
   - Another person, or a photo of the owner: stays locked.
   - Five minutes watching the locked screen, touching every 15 s, blinking naturally: no unlock.
   - Require Touch ID on, press the shortcut: Touch ID unlocks, and so does the blink gesture.
   - `tccutil reset Camera io.github.fukislim.stillhands`: touches do nothing, the shortcut unlocks as before, Settings says face unlock is paused.
   - The safety timer fires during an attempt: unlocks, camera stops.
   - Photo when touched and a face attempt on the same touch both work.
   - Dim light, glasses on and off: note how often it fails.
4. **Pull request description:** the Gate A table below, the Gate B results, the decisions and the risks.

## Gate A, measured on 2026-12-21

LFW, 7,701 images, 3,000 same-person and 3,000 different-person pairs, every detected face used (no pose filter). A face was found in 99.96% of images; 81.64% pass the unlock pose gate. 7.0 ms per image on an M5.

| Threshold | TAR | FAR |
|---|---|---|
| 0.30 | 98.63% | 1.30% |
| 0.35 | 98.33% | 0.27% |
| 0.37 (base: lowest with FAR ≤ 0.1%) | 98.13% | 0.03% |
| 0.40 | 97.73% | 0.00% |
| **0.42 (shipped, base + 0.05)** | **97.43%** | **0.00%** |
| 0.45 | 96.67% | 0.00% |
| 0.50 | 94.00% | 0.00% |

## Decisions

- **Face unlock is an extra path,** independent of Require Touch ID, default off. Without camera, model or template, nothing changes.
- **A touch starts the check, three quick blinks within 2.5 s confirm it.** The blinks stop a still photo and make sitting in front of the locked Mac unlikely to unlock it.
- **Face and Touch ID run side by side.** Whichever succeeds first unlocks.
- **The model is downloaded once, on demand,** from release `face-model-1`, checked against a SHA-256 compiled into the app, so the app stays small for everyone else. fp16 only.
- **The face template is a file,** `face.json`, `0600` in a `0700` folder excluded from backups. Release builds are ad-hoc signed, so a Keychain item would prompt for a password after every update, and nobody can answer a prompt while the keyboard is locked.
- **Nothing is shown until the owner is recognised.** A stranger's touch only turns the camera light on briefly.
- **Attempts are paced:** at least 12 s apart, at most 20 per lock.
- **The black-out cover stays up during a face check.**
- **One enrolled face, frontal only.** Set Up Again covers new glasses or a beard.
- **One shared camera session** for the photo and the face check.
- **The template is saved only after a successful try with blinks,** so a bad enrolment never becomes active.

## Risks

- **Weaker than the shortcut.** A video of the owner blinking unlocks without the shortcut, and bypasses Require Touch ID. The caption and README say so.
- **Blink detection is unproven** until Gate B passes.
- **Camera light on a touch,** up to 4 s, at most every 12 s, at most 20 times per lock.
- **A hosted file to keep alive.** If `face-model-1` is deleted, new setups fail; existing ones keep working.
- **First outbound connection** in an app with Accessibility access. Network monitors will show it.
- Intel Macs and macOS 13 to 26 are untested. CI runs arm64 on macOS 15.
- The training data of the SFace weights is unverified. The weights are Apache-2.0, but public face datasets are often scraped.
