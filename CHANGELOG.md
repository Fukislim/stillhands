# Changelog

All notable changes to this project are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.3.0] - 2026-12-28

### Added
- **Unlock with face** (experimental, off by default): touch the locked Mac, look at the camera and blink 3 times. Works next to the shortcut and Touch ID. Turning it on downloads an 18 MB face model from this repository's GitHub releases once; nothing is uploaded. Less secure and less battle-tested than Touch ID: a video of you can fool it. Tested so far by one person, on one Mac, without glasses.
- With **Unlock with face** set up, **Photo when touched** compares each photo with your face. Photos that show only you are deleted when you unlock, and the banner says how many show someone else or are unclear.
- **What's New** in the ✋ menu after an update, until you open it.

### Changed
- Homebrew's `zap` also removes `~/Library/Application Support/Stillhands`.
- The photo folder is readable only by your user account and left out of Time Machine backups.

### Fixed
- The safety timer also fires while a menu is open.
- The webcam turns off after 10 s if it never delivers a usable frame, instead of staying on until the next touch.
- A photo still saving when a new lock starts no longer counts toward the new lock's **Show Photos of Last Lock…**.

## [0.2.0] - 2026-09-30

### Added
- **Require Touch ID:** after the shortcut, unlocking also needs your fingerprint. The menu's Unlock item asks too; the safety timer does not. Falls back to the shortcut alone when no sensor is usable.
- **Photo when touched:** a webcam photo when someone touches the Mac while locked (first touch, then at most every 30 s, up to 20 per lock), saved to `~/Pictures/Stillhands/<day>/` and deleted after 3 months.
- The unlock banner says how often the Mac was touched while locked, and the menu offers **Show Photos of Last Lock…**.

### Changed
- **Quit Stillhands** is disabled while locked.

## [0.1.0] - 2026-09-25

### Added
- Menu-bar app that locks input with one global shortcut and unlocks with the same shortcut.
- Native menu (one- or two-finger click) with Lock Now, quick toggles, auto-unlock and a Settings window.
- Separate toggles for keyboard (including media keys), clicks & scrolling (including trackpad gestures), and pointer movement.
- Screen stays on and visible while locked; optional "Black out screens".
- Random three-modifier shortcut on first launch, a 🎲 button for a new one, and a recorder that rejects weak or system-reserved combos.
- Safety auto-unlock (off / 5 / 15 / 30 / 60 min, default 30).
- Open at login.
- Purple app icon and README banner built on the Twemoji palm-down hand (CC BY 4.0).
- Eight menu-bar icon styles in two rows, basic (hand, spread hand, padlock, eye) and funky (alien, genie lamp, cat, Eye of Horus), picked in the ✋ menu with side-by-side previews of the unlocked and locked look; the icon is dimmed until Accessibility is granted.
- Releases: every push to `prod` publishes a GitHub Release for the version in `Info.plist` and updates the Homebrew cask.
- Homebrew: `brew install --cask fukislim/tap/stillhands`.
- `make signing`: stable local code signature so Accessibility access survives rebuilds.
- Refuses to lock while a password field (Secure Input) is active.
