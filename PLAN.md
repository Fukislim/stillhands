# Plan

Face unlock shipped as experimental in 0.3.0. Its measurements, decisions and risks are in that pull request. Fixes from this list ship as 0.3.1.

1. **Check 0.3.1 by hand before releasing it.** These need a person, the camera or a permission change.
   - Hardened runtime: photo when touched, face setup and 10 face unlocks still work in the app from `make run`.
   - Lock with the shortcut while the ✋ menu is open: the menu closes.
   - Take Accessibility access away while the app runs, then click Lock Now: it refuses. Give access back: it locks again within a second or two.
   - Lock for 5 minutes, let the Mac sleep for longer, wake it: it unlocks.
   - Lid closed with an external webcam: a touch takes a photo.
2. **Decide on blocking modifier keys.** `flagsChanged` is not in the event mask, so Dictation by pressing Globe or ⌃ twice may work while locked. Try that on a locked Mac first. If it does, block `flagsChanged` while any modifier except Caps Lock is down and pass it when none is, so no modifier stays stuck.
3. **Test with more people and conditions.** Friends of the owner who wear glasses can record with the released app after setting up face unlock: `/Applications/Stillhands.app/Contents/MacOS/Stillhands --face-blink-test ~/Desktop/blinks.csv`. The file holds eye openness per frame, no images. Ask before sharing it and never commit it.
   - Glasses: clear, thick frames, reflections from the screen, tinted.
   - Eyes: narrow eyes, long lashes or heavy make-up, contact lenses.
   - Conditions: dim light, a window behind, head tilted, far away and close by, an external webcam.
   - Per case: 8 sets of 3 blinks, 10 s without blinking, 15 s of normal use, then 10 real unlocks. Pass: at least 7 of 8 sets unlock, normal use never does.
   - Recognition: set up without glasses and unlock with them, and the other way round. A close relative must stay locked out.
4. **Personal blink calibration,** only if those recordings show that one setting does not fit everyone. Measure how far someone's eyes close and reopen during setup and adjust `BlinkDetector` within fixed limits, so a poor calibration cannot make it accept natural blinks.
