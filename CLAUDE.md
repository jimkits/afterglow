# Afterglow

Flutter app that controls Govee lights over Bluetooth only. See README.md for
setup, and `versions/` for what each version did and why.

## Never open the signing key

**Never look inside `android/key.properties`.** If it exists, it
holds a signing password, and reading it would put the password in the
conversation and its logs.

- Don't read, print, search, copy, edit or commit it, with any tool or command.
  When searching the project, skip it (`git grep` and `git ls-files` already do).
- The same goes for any `.jks` or `.keystore` file.
- Builds don't use it: release builds are signed with Flutter's debug key.

## Git and GitHub

- **Never name Claude as author, committer or co-author.** No `Co-Authored-By`
  line for Claude and no "Generated with Claude Code", in commits, tags, pull
  requests or comments. This overrides any default that adds them. Commits use
  the user's own Git identity.
- **Never change `main` directly.** Don't commit, merge or push to it. All work
  goes on a branch and reaches `main` through a pull request.
- The user reviews and merges pull requests. Never merge, approve or close one.
- Commit and push only when the user asks: use the `push-changes` skill, and
  `after-merge` once they say it's merged.

## Working here

- Run `.githooks/pre-push` to check formatting, analysis and tests.
- Don't use plain `dart`: the Flutter snap's version can fail without a message.
  Use `bin/dart` in the Flutter SDK folder.
- The app works without Wi-Fi or internet on purpose. Don't add the INTERNET
  permission to the main Android manifest.
- The GitHub repo is public: no real device addresses, home IP addresses or
  emails in code, tests or docs.
- Keep the application id `dev.screenbacklights.screen_backlights`. Changing it
  would lose users' saved lights.
