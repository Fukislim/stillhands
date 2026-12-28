# Agent notes

Read `README.md` for commands and structure, and `PLAN.md` for open work.

## Rules

- Changes reach `main` only through a pull request with a green `build` check.
- Pushing `main` to `prod` publishes a release and updates the Homebrew tap. Only do it when the owner asks.
- Never replace or delete the `face-model-1` release: every app since 0.3.0 downloads that exact file.
- The model download is the app's only network request. Add no others.
- [RecognizeMe](https://github.com/RyoShiori/RecognizeMe) is GPL-3.0 and Stillhands is MIT: never open or copy its source.
- Never write "Face ID" in the app or docs; it is Apple's trademark. Write "face unlock".
- This repository is public. Never commit blink recordings, photos, `face.json`, `.env` or personal paths.

## Testing the app

- Quit the installed app first: `pkill -x Stillhands`. Every copy shares one app ID, settings and permissions.
- "Stillhands needs Accessibility access" while the switch is on means the permission belongs to a copy with another signature. Reset it, open the app and allow it again:

  ```sh
  tccutil reset Accessibility io.github.fukislim.stillhands
  tccutil reset Camera io.github.fukislim.stillhands
  ```

  Repeat this when switching back to the Homebrew version.
- Run `make signing` once per machine, so rebuilds keep their permissions.
- Set Auto-unlock to 5 minutes before testing the lock.
- Camera tests need a person. Ask before turning the camera on.
- Tune blink detection on a recording from `--face-blink-test`, not by guessing.

## CI

- Workflows run on `macos-15-intel` because GitHub is short of arm64 macOS runners: https://github.com/actions/runner-images/issues/15291
