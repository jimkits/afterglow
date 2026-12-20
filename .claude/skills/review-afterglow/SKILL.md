---
name: review-afterglow
description: Reviews code changes in the Afterglow app (Flutter, Govee lights over Bluetooth) for bugs in connections, light state, the Govee protocol, privacy and UI. Use when asked to review changes, a branch or a PR in this repo, or before committing or pushing.
---

# Review Afterglow

Report problems; don't fix them unless asked. Never send commands to a real
light or install on a phone as part of a review.

## 1. Find what changed

- If given a branch, PR or path, review that.
- Otherwise review uncommitted changes, including untracked files
  (`git status --short`, `git diff HEAD`).
- If nothing is uncommitted, review the branch against `main`.
- If the repo has no commits yet, review everything in `lib/`, `test/` and the
  Android and iOS manifests.

Read each changed file whole, plus the code that calls it. Most bugs here come
from timing between files, which a diff alone doesn't show.

## 2. Run the checks

    flutter analyze
    flutter test
    sdk=$(flutter --version --machine | sed -n 's/.*"flutterRoot": "\(.*\)".*/\1/p')
    "$sdk/bin/dart" format --output=none --set-exit-if-changed lib test

Don't use plain `dart`: the Flutter snap's version can fail without a message.

## 3. Look for these, in this order

**Connections** (`light_controller.dart`, `govee_ble.dart`)
- The app connects only when the user opens or switches a light. Launching,
  searching and listing must never connect: a light may be a neighbor's.
- Every connection ends: 30 seconds after last use, on leaving the app, and on
  "Forget this light". The open light's page is the only exception to the
  30 seconds.
- Timers, stream subscriptions and searches are canceled on every way out,
  including errors and `dispose`.
- Nothing carries on wrongly after an `await` if the light was forgotten, the
  page closed or the app paused in the meantime.

**Light state** (`light_session.dart`)
- The screen never claims a state the app doesn't know. Not connected must not
  look like a confirmed "off".
- A late or old reply can't overwrite a change the user just made.
- Resends stop, and a power tap that can't be delivered is dropped. A light must
  never switch by surprise later.
- Dragging a slider stays rate-limited, and its last value is always sent.

**Govee protocol** (`govee_ble.dart`)
- Bluetooth packets are 20 bytes and end in an XOR checksum. Brightness is 1-100.
- Replies are untrusted: short, malformed or unexpected data must not crash the
  app.
- Govee doesn't document Bluetooth. A new or changed command needs a source or a
  test on a real light; say so if it has neither. Only the H618A is confirmed.

**Saved data**
- Lights saved by an older version still load. A new field needs a default.
- The application id stays `dev.screenbacklights.screen_backlights`. Changing it
  makes phones treat the app as a new one and lose saved lights.

**Privacy and permissions** (the GitHub repo may be public)
- No real device addresses, home IP addresses, emails, keys or signing files, in
  code, tests or docs. Tests use made-up values such as 192.0.2.1.
- The main Android manifest has no INTERNET permission, and stays that way.
- No new permission, network service, analytics or account without a clear need.
- New dependencies: check the license. flutter_blue_plus is already limited to
  personal and nonprofit use.

**Screens**
- Errors say what to do next, in plain words.
- Naming a light stays optional, and nothing interrupts the user to ask.
- Long names, large text and small screens don't overflow. Icon-only buttons
  have a tooltip.

**Tests**
- Changed behavior has a test that would fail without the change. Timing is
  tested with `tester.pump`, not real waiting, and never with a real network.

## 4. Confirm before reporting

For each suspected bug, trace the exact steps that trigger it. Drop it if you
can't. Don't report style the formatter or analyzer already covers, personal
preference, or problems that were there before the change, unless they are
serious; label those as existing.

## 5. Report

Start with one line: ready, or not ready and why. Then list findings, worst
first, each with:

- **Severity:** must fix (wrong behavior, crash, privacy leak), should fix, or
  minor
- **Where:** file and line
- **What happens:** the steps and the result the user would see
- **Fix:** one or two sentences

End with the results of the three checks, and anything that can only be
confirmed on a real light. If there are no findings, say so; don't invent some.
