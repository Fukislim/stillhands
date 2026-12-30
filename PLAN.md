# Plan

Face unlock shipped as experimental in 0.3.0. Its measurements, decisions and risks are in that pull request.

1. **Test with more people and conditions.** Friends of the owner who wear glasses can record with the released app after setting up face unlock: `/Applications/Stillhands.app/Contents/MacOS/Stillhands --face-blink-test ~/Desktop/blinks.csv`. The file holds eye openness per frame, no images. Ask before sharing it and never commit it.
   - Glasses: clear, thick frames, reflections from the screen, tinted.
   - Eyes: narrow eyes, long lashes or heavy make-up, contact lenses.
   - Conditions: dim light, a window behind, head tilted, far away and close by, an external webcam.
   - Per case: 8 sets of 3 blinks, 10 s without blinking, 15 s of normal use, then 10 real unlocks. Pass: at least 7 of 8 sets unlock, normal use never does.
   - Recognition: set up without glasses and unlock with them, and the other way round. A close relative must stay locked out.
2. **Personal blink calibration,** only if those recordings show that one setting does not fit everyone. Measure how far someone's eyes close and reopen during setup and adjust `BlinkDetector` within fixed limits, so a poor calibration cannot make it accept natural blinks.
3. **Check Dictation on a locked Mac.** 0.4.1 blocks modifier keys, tested with simulated key presses only. Turn on Dictation with ⌃ or Globe twice as its shortcut, lock, and press it: nothing may start. If it still does, macOS handles that key before apps can block it, so say so under Known limits in the README.
