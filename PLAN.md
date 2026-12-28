# Plan for unlocking with your face

Branch `feat/face-unlock`, one pull request. Before the pull request merges, cut this file down to the section "After 0.3.0".

All code, tests and docs are committed. What is left needs the owner: a GitHub release, a camera and a face.

## Rules that still apply

1. **Clean room.** [RecognizeMe](https://github.com/RyoShiori/RecognizeMe) is GPL-3.0 and Stillhands is MIT. Do not open, read or copy any `.swift`, `.py` or `.sh` file from that repository. Take no models, sounds, animations or strings from it.
2. **No private API.** Only public Vision, AVFoundation and Core ML.
3. **One network request, started by the user:** the model download. No update checks, no telemetry, no background retries.
4. **No "Face ID"** in text, and no `faceid` SF Symbol.
5. No push, no merge and no GitHub release without the owner's word.

## Open

1. **Create the model release.** Ask the owner first. Upload exactly `dist/FaceModel.mlpackage.zip` from this worktree: 17,857,579 bytes, SHA-256 `b824c7be66464cceb9ec8d2799682d15de39da40723c8080820170fd98df350a`, the value of `FaceModelStore.sha256`. `make clean` deletes it, and `make model` may produce a zip with another hash; then the constant must change too. The command is in the README under Releasing.
2. **Gate B, blinks: passes on one recording, live check open.** Measured on 2026-12-28 by replaying the owner's recording (`dist/blinks.csv`, local only, never commit it) through the detector, at 30 fps and at half that rate:

   | | Before | After |
   |---|---|---|
   | Sets of 3 quick blinks that unlock | 5 of 8 | 8 of 8 (set 1 was blinked late, inside the window of set 2) |
   | Unlocks in 25 s of not blinking and normal use | 0 | 0, for an attempt started at any of 747 frames |

   Eyes reopen to only about 0.65 × baseline between quick blinks, so a blink now ends on a rise of 0.15 × baseline instead of at 0.75 ×. Deliberate sets took at most 0.8 s and the closest three natural blinks 2.2 s, so the window went from 2.5 s to 1.5 s.

   Still open: a live run in the locked app. Glasses move to "After 0.3.0", because the owner wears none. The settings are tuned on the same recording they are measured on, from one person.
3. **Before release:** the version is already 0.3.0. Change the changelog heading to `[0.3.0] - <date>`. **What's New** links to `CHANGELOG.md` at tag `v0.3.0`, so it gives a 404 until the release exists.
4. **Acceptance on this MacBook**, with `dist/Stillhands.app`:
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
   - Setup: the ring fills, each blink fills a mark, Try Again after slow blinks does not record the face again, Done closes the sheet.
   - Photo when touched on: your own touch leaves no photo after unlocking by face, by shortcut and by Touch ID. Someone else's touch leaves a photo, and the banner says "Someone else in 1 photo". After the safety timer all photos stay.
   - Look down at the keyboard while touching and unlock by shortcut: the photo may stay as unclear, but must not say someone else.
   - What's New shows in the menu after the update and is gone after a click.
   - Dim light: note how often it fails.
5. **Pull request description:** the Gate A table below, the Gate B results, the decisions and the risks.

## After 0.3.0

Fixes from this section ship as 0.3.1.

1. **Test with more people and conditions.** Friends of the owner who wear glasses can record with the released app after setting up face unlock: `/Applications/Stillhands.app/Contents/MacOS/Stillhands --face-blink-test ~/Desktop/blinks.csv`. The file holds eye openness per frame, no images. Ask before sharing it and never commit it.
   - Glasses: clear, thick frames, reflections from the screen, tinted.
   - Eyes: narrow eyes, long lashes or heavy make-up, contact lenses.
   - Conditions: dim light, a window behind, head tilted, far away and close by, an external webcam.
   - Per case: 8 sets of 3 blinks, 10 s without blinking, 15 s of normal use, then 10 real unlocks. Same bar as Gate B: at least 7 of 8 sets unlock, normal use never does.
   - Recognition: set up without glasses and unlock with them, and the other way round. A close relative must stay locked out.
2. **Personal blink calibration,** only if those recordings show that one setting does not fit everyone. Measure how far someone's eyes close and reopen during setup and adjust `BlinkDetector` within fixed limits, so a poor calibration cannot make it accept natural blinks.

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

## Photo sorting, measured on 2026-12-28

Every fourth LFW pair, one reference photo per person (the app uses five).

| Photo shows | Kept as someone else | Kept as unclear | Deleted |
|---|---|---|---|
| Same person, 613 photos | 30, of which 26 have a second face | 132 | 451 |
| Someone else, 629 photos | 514 | 115 | 0 |
| Both, 629 photos | 510 | 118 | 1 |

## Decisions

- **Own photos are deleted on unlock** at similarity 0.5 or more with exactly one face, stricter than the 0.42 for unlocking. Someone else is below 0.3. Photos from the attempt that unlocked count as the owner's, because blinking eyes match badly. The safety timer deletes nothing, since nobody proved who they are.
- **A menu item instead of a changelog popup,** because macOS already asks for Accessibility again after an update.

- **Face unlock is an extra path,** independent of Require Touch ID, default off. Without camera, model or template, nothing changes.
- **A touch starts the check, three quick blinks within 1.5 s confirm it.** The blinks stop a still photo and make sitting in front of the locked Mac unlikely to unlock it.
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
- **Blink detection is tuned on one person** without glasses, on one camera.
- **Camera light on a touch,** up to 4 s, at most every 12 s, at most 20 times per lock.
- **A hosted file to keep alive.** If `face-model-1` is deleted, new setups fail; existing ones keep working.
- **First outbound connection** in an app with Accessibility access. Network monitors will show it.
- Intel Macs and macOS 13 to 26 are untested. CI runs arm64 on macOS 15.
- The training data of the SFace weights is unverified. The weights are Apache-2.0, but public face datasets are often scraped.
