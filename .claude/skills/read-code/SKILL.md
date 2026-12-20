---
name: read-code
description: Reads the Afterglow project in depth before working on it - CLAUDE.md, then the README, then every source file, skipping files that are off limits. Use when asked to read the code, read the project, get familiar with the codebase or get up to speed.
---

# Read the code

Read only. Don't change files, install anything or send commands to a light.

## 1. Know what's off limits

Never open these, with any tool or command, even if asked to read "everything":

- `android/key.properties`
- any `.jks` or `.keystore` file
- anything else CLAUDE.md forbids, or listed under `permissions.deny` in
  `.claude/settings.json`

If a read is blocked, skip that file. Don't try another way.

## 2. Read in this order

Read each file whole, not just search results or the first lines.

1. `CLAUDE.md`
2. `README.md`, then the newest file in `versions/`: what was built and why
3. `pubspec.yaml` and `lights.json`
4. `lib/`, following how the app is built up:
   `light.dart`, `govee_ble.dart`, `bluetooth_search.dart`,
   `light_session.dart`, `light_controller.dart`, `main.dart`, `home_page.dart`,
   `control_page.dart`, then the rest
5. `test/`
6. Setup: `android/app/build.gradle.kts`,
   `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`,
   `.githooks/`, `.github/workflows/`, `assets/icon/generate.sh` and the other
   skills in `.claude/skills/`

Files may have been added or renamed since this was written. This lists what
Git would include, so ignored files such as `key.properties` stay out:

    git ls-files -co --exclude-standard -- lib test .githooks .github .claude ':!*.jks' ':!*.keystore' ':!*key.properties'

Skip what tells you nothing: images, `pubspec.lock`, `build/`, and the files
Flutter generates in `android/`, `ios/` and `linux/`.

Then run `git status --short` and `git log --oneline -10` to see what's in
progress.

## 3. Report back

Keep it short:

- what the app does and how its parts fit together, with the main files linked
- how a tap on the power button reaches a light
- anything that looks wrong, or where the README or CLAUDE.md no longer matches
  the code
- which files you skipped, and why

Say only what you read in the code. If something is unclear, say so.
