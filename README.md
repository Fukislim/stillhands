<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/banner-dark.png">
    <img src="assets/banner-light.png" width="700" alt="Stillhands: lock your keyboard, trackpad and mouse. Your screen stays on.">
  </picture>
</p>

<p align="center">A tiny, open-source <b>keyboard lock</b> and <b>mouse lock</b> for macOS.</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-black" alt="macOS 13+">
  <a href="https://github.com/fukislim/stillhands/actions/workflows/ci.yml"><img src="https://github.com/fukislim/stillhands/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
</p>

<p align="center">
  <img src="docs/images/menu-light.png" width="300" alt="Stillhands menu, light mode">
  <img src="docs/images/menu-dark.png" width="300" alt="Stillhands menu, dark mode">
</p>

## Why

Sometimes you want your Mac to keep showing something while nobody can touch it:

- a toddler watching a video, or a video call with the grandparents
- the cat walking across the keyboard
- wiping the keyboard and trackpad clean (turn on **Black out screens** so smudges show up)
- a presentation, recipe or dashboard that has to stay put
- an AI coding agent working while you grab a drink, with its progress on screen for everyone to see

Stillhands is a keyboard lock, mouse lock and trackpad lock in one. Press your shortcut and input stops. The screen stays awake and visible. Press the same shortcut again and everything works again.

| | Screen | Locks | Unlock |
|---|---|---|---|
| **Stillhands** | Stays on and visible (black-out optional) | Keyboard, clicks & scrolling, pointer: pick any | Your own shortcut |
| Keyboard Lock (App Store) | Blacked out | Keyboard, mouse, trackpad | Fixed ⌘⇧⎋ |
| KeyboardCleanTool | Darkened | Keyboard, optionally trackpad & mouse | Hold a mouse button |

deadkeys and KeyClean are good too, but they only lock the keyboard.

### Leave your AI agents working in plain sight

Running Claude Code, Codex, Cursor, Aider or another AI coding agent? Lock your Mac and go get a coffee. The screen stays on and the Mac stays awake, so your agents keep working and their progress stays visible. Anyone walking past sees what you're working on and that the work is moving along (not that you're slacking off). Nobody can type into your terminal, approve a prompt or close a window while you're away.

For longer breaks, set **Auto-unlock after** to 60 min or Off in the ✋ menu, and leave **Black out screens** off so the agents' output stays readable.

## Install

With [Homebrew](https://brew.sh):

```sh
brew install --cask fukislim/tap/stillhands
```

Then open Stillhands and grant **Accessibility** access when asked (System Settings › Privacy & Security › Accessibility). Stillhands needs it to block input.

Or manually:

1. Download `Stillhands-x.y.z.zip` from [Releases](https://github.com/fukislim/stillhands/releases), unzip it, and move **Stillhands.app** to `/Applications`.
2. Open it. The build is ad-hoc signed, not notarized, so macOS blocks the first launch:
   - **macOS 15 and later:** open System Settings › Privacy & Security, scroll down and click **Open Anyway**.
   - **macOS 13–14:** right-click the app, choose **Open**, then confirm.
   - Or in Terminal: `xattr -dr com.apple.quarantine /Applications/Stillhands.app`
3. Grant **Accessibility** access when asked (System Settings › Privacy & Security › Accessibility). Stillhands needs it to block input.

A ✋ appears in your menu bar. It changes while locked (a crossed-out hand, by default), and is dimmed until Accessibility access is granted.

## Use

- **Lock:** press your shortcut, or click ✋ (one or two fingers) › **Lock Now**.
- **Unlock:** press the same shortcut again. With **Require Touch ID** on, a Touch ID prompt follows: touch the sensor to unlock.
- **Unlock with face** (experimental, off by default): touch the locked Mac and look at the camera. When the banner says **Blink 3 times quickly**, do that within 1.5 seconds. It works next to the shortcut and Touch ID, never instead of them. It is less secure and less battle-tested than Touch ID; see [Security & privacy](#security--privacy).
- **Quick options:** the ✋ menu toggles what gets locked, black-out and the auto-unlock timer with one click.
- **Menu bar icon:** pick a style right in the ✋ menu, from a basic row (hand, spread hand, padlock, eye) and a funky row (alien, genie lamp, cat, Eye of Horus). Each option previews its unlocked and locked look side by side.
- **Settings…** (⌘,) opens the full window: record or randomize the shortcut, open at login.
- **Forgot it?** The safety timer unlocks on its own (30 minutes by default).
- **Who touched it?** With **Photo when touched** on, the webcam takes a photo when someone types, clicks or moves the pointer while locked. When you unlock, the banner says how often it was touched, and the ✋ menu offers **Show Photos of Last Lock…**. With **Unlock with face** on as well, photos that show only you are deleted when you unlock, and the banner tells you about the rest: "Someone else in 1 photo".
- **What's new?** After an update the ✋ menu shows **What's New** until you open it. It opens the changelog in your browser.

On first launch Stillhands picks a **random shortcut** such as ⌃⌥⇧J. It's shown next to **Lock Now** in the menu. Remember it: it is never shown on screen while locked, and the menu hides it while locked too.

<p align="center">
  <img src="docs/images/hud.png" width="360" alt="Input locked banner">
</p>

<p align="center">
  <img src="docs/images/settings-light.png" width="330" alt="Settings window, light mode">
  <img src="docs/images/settings-dark.png" width="330" alt="Settings window, dark mode">
</p>

<p align="center">
  <img src="docs/images/face-setup.png" width="700" alt="Setting up face unlock: a ring fills while it learns your face, then each blink is marked">
</p>

## Settings

These are all the settings there are. The shortcut and Open at login live in Settings…; everything else is in the ✋ menu (and most of it in Settings too).

| Setting | Default | What it does |
|---|---|---|
| Keyboard | On | Blocks every key, including media, volume and brightness keys. Your shortcut still works. Modifier keys on their own get through, see [Known limits](#known-limits). |
| Clicks & scrolling | On | Blocks mouse buttons, taps, scrolling and trackpad gestures. |
| Pointer movement | On | Freezes the cursor where it is. |
| Black out screens | Off | Also covers every display with black while locked. |
| Photo when touched | Off | Takes a webcam photo when someone touches the Mac while locked: on the first touch, then at most every 30 s, up to 20 per lock. The first 2 seconds after locking don't count, so letting go of the trackpad is not a touch. Saved to `~/Pictures/Stillhands/<day>/<time>.jpg` and deleted after 3 months. With **Unlock with face** on, photos that show only you are deleted when you unlock. |
| Shortcut | Random | **Record** your own (at least two modifier keys) or roll a new one with 🎲. |
| Require Touch ID | Off | After the shortcut, unlocking also needs your fingerprint. Without a usable sensor (lid closed, keyboard without Touch ID) the shortcut alone unlocks. |
| Unlock with face | Off | Experimental. Touch the locked Mac, look at the camera and blink 3 times to unlock. Less secure and less battle-tested than Touch ID: a video of you can fool it. Turning it on downloads an 18 MB face model once and records your face. **Remove Face Data** deletes both. |
| Auto-unlock after | 30 min | Safety net: unlocks by itself, also without Touch ID. Off / 5 / 15 / 30 / 60 min. |
| Menu bar icon | Hand | Basic: Hand, Spread Hand, Padlock, Eye. Funky: Alien, Genie Lamp, Cat, Eye of Horus. |
| Open at login | Off | Starts Stillhands when you log in. |

## Security & privacy

- **Random shortcut.** You get a three-modifier combo such as ⌃⌥⇧J, which is hard to hit by accident (or by a curious kid). Combos that macOS already uses (screenshots, lock screen, Spotlight, Force Quit, …) are refused.
- **The shortcut is not a password.** There are only 138 random ones. After a wrong combination with two or more modifier keys, every shortcut is ignored for 2 seconds, so sweeping over the keyboard doesn't unlock. Someone patient can still try them all in about 5 minutes. Turn on **Require Touch ID** if that matters. If you mistype your own shortcut, wait 2 seconds.
- **Never shown while locked.** The "Input locked" banner doesn't reveal how to unlock.
- **No surprises with passwords.** Stillhands refuses to lock while a password field is focused (see below).
- **Touch ID, if you want it.** With **Require Touch ID** on, knowing the shortcut is not enough. The fingerprint check is done by macOS; Stillhands only hears yes or no. Quit is disabled while locked. Keep both **Keyboard** and **Clicks & scrolling** locked, though: with either one free, someone can still force-quit Stillhands, and input comes back.
- **Photos stay local.** Photos are plain JPEGs in `~/Pictures/Stillhands`, readable only by your user account, left out of Time Machine backups, and removed after 3 months. The camera light is on while a photo is taken. These are photos of other people, so check the privacy rules where you use them (in the EU: the GDPR).
- **Whose photo is it?** With **Unlock with face** on, each photo is compared with your face on your Mac. A photo is deleted only after you unlock yourself, not when the safety timer does, and only if it shows one face that clearly matches yours. If you unlock with your face, photos taken since that attempt began are deleted too, unless they show more than one face or someone who is clearly not you. The rest count as "someone else" or "unclear". It can be wrong: someone holding up a photo of you may have that picture deleted. Nothing about other people's faces is stored besides the photo. This is face recognition of other people, which has stricter rules than taking photos, especially at work (in the EU: the GDPR).
- **Face unlock is the weakest way in.** It is less secure and less battle-tested than Touch ID. A video of you blinking can unlock your Mac, and a close relative may pass as you. It adds a way in next to the shortcut and Touch ID, so turning it on makes your Mac easier to unlock, never harder. Leave it off if you lock for security rather than against toddlers and cats.
- **Your face stays on your Mac.** Setup keeps 5 face measurements (128 numbers each, no image) in `~/Library/Application Support/Stillhands/face.json`, readable only by your user account and left out of backups. Face unlock keeps camera frames in memory only. On the [LFW](https://vis-www.cs.umass.edu/lfw/) photo benchmark it accepted 97.4% of same-person pairs and none of 3,000 different-person pairs. That benchmark says nothing about blinks, your camera or your light.
- **One download, started by you.** Stillhands makes no network connection, except one download that you start by turning on **Unlock with face**. It fetches the face model (18 MB) from this repository's GitHub releases, checks it against a SHA-256 built into the app, and stores it in `~/Library/Application Support/Stillhands`. Nothing is uploaded. **Remove Face Data** deletes the model and your face template.
- **No tracking.** No analytics, no update checks, no uploads. Accessibility access is used only to block input, Camera access only for **Photo when touched** and **Unlock with face**.

## Known limits

- **Password fields.** While a password field has focus, macOS turns on Secure Input and hides keystrokes from all apps, including Stillhands. Stillhands therefore won't lock at that moment, because it couldn't see your unlock shortcut. For the same reason, if a password field takes focus while locked, typing reaches that field.
- **Modifier keys on their own.** ⌘, ⌥, ⌃, ⇧, Caps Lock and Globe are not blocked and don't count as a touch. A macOS shortcut made of only those keys, such as pressing Globe or ⌃ twice for Dictation, may still work while locked.
- **Touch ID prompt.** With **Black out screens** on, the black-out lifts while the prompt is shown, so you can see it. While clicks and keys are locked, the prompt's Cancel button can't be used either; it closes by itself after 30 seconds and Stillhands stays locked. After too many failed fingers macOS locks Touch ID until you enter your password, so Stillhands stays locked until the safety timer.
- **Face unlock is experimental** and still a work in progress: so far it was tested by one person, on one Mac, without glasses. A video of you, or a photo with the eyes cut out, can fool it, and close relatives may be accepted. Bad light makes it fail, and so does **Black out screens** in a dark room, because the screen no longer lights your face. The shortcut always works. If you will sit in front of the locked Mac for a long time, turn it off: natural blinking can, rarely, look like the gesture. It has only been tried on Apple silicon with macOS 27.
- **Hardware buttons.** The power / Touch ID button and a forced restart can't be blocked. That's also your last-resort escape.
- **Key labels use the US layout.** On other layouts the shortcut is the same physical keys, but the label may show a different character.
- **Release builds are ad-hoc signed** (no paid Apple Developer ID). Updating to a new release (also via `brew upgrade`) therefore asks for Accessibility again: remove Stillhands from the Accessibility list with **−** and add it again. Until you do, the ✋ in the menu bar is dimmed. With **Photo when touched** or **Unlock with face** on, macOS asks for Camera access again too.
- **Fails open.** If Stillhands quits or crashes while locked, input comes straight back.

## Build from source

You need Swift 6 (Xcode or just the Command Line Tools). Releases are built on GitHub's macOS 15 runners with a macOS 13 deployment target, so the app runs on macOS 13 Ventura and later.

```sh
make signing
make check
make run
make docs
make icon
```

| Command | Does |
|---|---|
| `make signing` | Once per machine: a local signing certificate in its own keychain file, so macOS keeps Accessibility access across rebuilds. Its random password goes into the git-ignored `.env` (see `.env.example`). |
| `make check` | Build with warnings as errors, then the unit tests. |
| `make test` | Unit tests only. |
| `make run` | Builds `dist/Stillhands.app` (universal) and opens it. |
| `make docs` | Re-renders the screenshots in `docs/images`. |
| `make icon` | Re-draws the app icon, `assets/logo.png` and the README banners from `assets/palm-down-hand.svg`. |
| `make model` | Rebuilds `dist/FaceModel.mlpackage.zip`, the face unlock model, from the OpenCV Zoo original (needs [uv](https://docs.astral.sh/uv/)). It prints the zip's SHA-256, which must match `FaceModelStore.sha256`. |
| `make clean` | Removes `.build` and `dist`. |

`make` on its own lists all targets.

The app binary (`dist/Stillhands.app/Contents/MacOS/Stillhands`) has three developer flags for face unlock:

| Flag | Does |
|---|---|
| `--install-face-model [url or path]` | Installs the model without the setup sheet. A local zip must match the built-in SHA-256. |
| `--face-eval <lfw-dir> <pairs.txt>` | Measures recognition on LFW: faces found, then acceptance rates per threshold. |
| `--face-blink-test [file.csv]` | Turns on the camera for a guided test of about a minute: no blinking, 8 sets of 3 blinks, then normal use. Prints the blinks counted per part and whether they would unlock, and saves the eye openness per frame, no images (default `dist/blinks.csv`). |

```
Sources/StillhandsCore   pure logic: shortcuts, reserved combos, the event policy, face matching, blinks and photo sorting (unit-tested)
Sources/Stillhands       the app: event tap, menu bar, settings window, HUD, black-out, camera, face unlock, docs renderer
scripts/                 build, signing, icon, screenshot, face model and Homebrew cask scripts
```

How it works: a single `CGEventTap` sees every input event. The pure `EventPolicy` decides whether to pass it, block it or toggle the lock. While locked, a display-sleep assertion keeps the screen awake.

Face unlock: a blocked touch starts the camera. Vision finds the face and five landmarks, which align it to 112 × 112 pixels. A Core ML model ([SFace](https://github.com/opencv/opencv_zoo/tree/main/models/face_recognition_sface)) turns that into 128 numbers, compared with yours by cosine similarity. Blinks come from the height of Vision's eye outlines.

### Releasing

Pushing to the **`prod`** branch publishes a release. GitHub Actions tests and builds the app, then creates the GitHub Release `v<version>` with the zip attached. The version comes from `CFBundleShortVersionString` in `Resources/Info.plist`; if that version is already released, the run is skipped. So to ship: bump the version (and `CHANGELOG.md`) on `main`, then `git push origin main:prod`.

The same run updates the Homebrew cask in [`fukislim/homebrew-tap`](https://github.com/fukislim/homebrew-tap) (generated by `scripts/make-cask.sh`). It pushes with an SSH deploy key that can write only to the tap: the public key is a deploy key on `fukislim/homebrew-tap`, and the private key is the secret `HOMEBREW_TAP_DEPLOY_KEY` in this repository. Without the secret the tap step is skipped.

The face model has its own release, `face-model-1`, made once by hand from the output of `make model`:

```sh
gh release create face-model-1 dist/FaceModel.mlpackage.zip Resources/FaceModel-LICENSE.txt --prerelease --latest=false \
  --title "Face model 1 (experimental)" --notes "SFace from OpenCV Zoo (Apache-2.0), converted to Core ML. Downloaded by Stillhands when Unlock with face is turned on."
```

Every released app downloads from that tag, so never replace or delete its asset. A new model gets a new tag (`face-model-2`), a new URL and SHA-256 in `FaceModelStore`, and a new `FaceTemplate.currentModelID`, which asks everyone to set up their face again.

## Contributing

Issues and pull requests are welcome. Stillhands is deliberately small: new settings need a very good reason. Run `make check` before opening a PR.

## License

[MIT](LICENSE). The hand in the logo is the "palm down hand" from [Twemoji](https://github.com/jdecked/twemoji) (© Twitter, Inc. and other contributors), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and recoloured.

The face unlock model is [SFace](https://github.com/opencv/opencv_zoo/tree/main/models/face_recognition_sface) from OpenCV Zoo, licensed under [Apache-2.0](https://www.apache.org/licenses/LICENSE-2.0) and converted to Core ML at half precision by `scripts/convert-face-model.py`. It is not part of the app: it is downloaded when you turn on **Unlock with face**, and its licence ships as `FaceModel-LICENSE.txt` in the app and in the release.
