---
name: push-changes
description: Puts finished Afterglow changes on a new branch with a version file, commits, pushes and opens a pull request for the user to merge. Use only when the user asks to push, ship or open a PR for the changes; never on your own initiative.
---

# Push changes

Being asked to push covers every step here, so don't ask again for each one.
Stop and tell the user if a step fails. Never force-push, skip the Git hook
(`--no-verify`) or merge.

## 1. Look at what's there

    git status --short
    git branch --show-current
    git fetch --prune origin
    git ls-remote --heads origin main

- **No `main` on GitHub:** a pull request has nothing to merge into. Stop and
  ask the user how to create it. Don't push to `main` yourself.
- **Nothing to push:** say so and stop.
- **Already on a feature branch with an open pull request:** add to that branch
  and its version file instead of making new ones.

Read the full diff, including new files. If something looks unfinished or
unrelated, ask before including it.

## 2. Create a branch

From `main`, named after the change, such as `feature/auto-search` or
`fix/search-bar`. Uncommitted changes come along:

    git switch -c <branch>

If `main` is behind `origin/main`, branch from `origin/main` instead. If Git
says that would overwrite changes, stop and tell the user.

## 3. Add the version file, if the app changed

Only changes to the app itself get a new version. These are app files:

    lib/  assets/  android/  ios/  linux/  lights.json  LICENSE.md
    pubspec.yaml  pubspec.lock

`LICENSE.md` and `lights.json` count, because they're built into the app.

Check with:

    git diff --name-only origin/main -- lib assets android ios linux lights.json LICENSE.md pubspec.yaml pubspec.lock
    git ls-files --others --exclude-standard -- lib assets android ios linux lights.json LICENSE.md pubspec.yaml pubspec.lock

If both print nothing, as for changes to tests, docs, skills or the workflow
only, skip the rest of this step: no version file and no version change. The
commit message and pull request describe the change instead.

If `versions/` already has a file for this work that isn't on `origin/main`,
bring it up to date and use its version. Otherwise:

1. Pick the next version after the newest file: 1.0 → 1.1 for features and
   fixes. Only go to 2.0 if the user says so.
2. Write `versions/<version>.md` for future agents: what changed, why, what was
   learned, and what isn't confirmed on a real light. Cover only this version,
   and leave older files alone.
3. Set `version:` in `pubspec.yaml` to match, and raise the number after `+` by
   one: `1.0.0+1` → `1.1.0+2`. Android needs it to go up.

Update `README.md` and `CLAUDE.md` if the change made them wrong.

## 4. Check

Run `.githooks/pre-push`. If it fails, fix problems caused by these changes and
run it again. Report anything else.

## 5. Commit

    git add -A
    git diff --cached --name-only

Read the list before committing. The repo is public, so there must be no
`key.properties`, `.jks`, `.keystore`, build output, real device or home IP
addresses, or emails. If a signing file is listed, unstage it without opening it
and tell the user.

Write a short message that says what changed, such as "Stop the search bar when
Bluetooth is off". Add a body only if the reason isn't obvious.

**Never name Claude:** no `Co-Authored-By`, no "Generated with", no `--author`.
Then confirm:

    git log origin/main..HEAD --format='%an | %cn%n%B'

Both names must be the user's, with no mention of Claude as an author. If not,
fix it before pushing.

## 6. Push and open the pull request

    git push -u origin <branch>
    gh pr create --base main --head <branch> --title "<title>" --body "<body>"

In the body, say what changed and why, how it was tested, and what still needs
checking on a real light. Don't mention Claude.

## 7. Hand over

Give the user the pull request link, the version, and anything they should check.
Then stop: they review and merge it. When they say it's merged, use the
`after-merge` skill.
