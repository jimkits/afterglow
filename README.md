# Afterglow

A small Flutter app that controls the Govee lights behind the TV: on/off,
brightness and color. It talks to them directly over Bluetooth, with no account,
Wi-Fi or cloud. The installed app has no internet permission at all.

Which Bluetooth names count as lights is set in [lights.json](lights.json).

Govee doesn't document its Bluetooth commands, so they're based on other
open-source projects and may not suit every model. It works with the H618A.

<img src="docs/home.png" alt="The list of lights, each with an on/off button" width="260"> <img src="docs/light.png" alt="One light's power, brightness, color and white controls" width="260">

## Tech stack

- **Flutter** and **Dart**, with Material 3 for the interface
- **flutter_blue_plus** for Bluetooth
- **shared_preferences** to remember lights and their names on the phone
- **flutter_test** for tests, which need no lights

There is no server, account or database.

## Prerequisites

- [Flutter](https://docs.flutter.dev/get-started/install) 3.44 or newer
- The Android SDK (installed with Android Studio) and Java 17 or newer
- An Android phone with Android 7 or newer and
  [USB debugging](https://developer.android.com/studio/debug/dev-options)
  turned on
- A Govee light, to control something. Emulators can't reach real lights.

Run `flutter doctor` to check the setup.

## Run locally

    git clone https://github.com/jimkits/afterglow.git
    cd afterglow
    flutter pub get
    flutter run  # with the phone plugged in

Close Govee Home first: a light may accept only one Bluetooth connection at a
time.

To install a version that runs without the computer:

    flutter build apk --release
    flutter install --release

## Test

    flutter analyze
    flutter test

## Turn on the Git hook

Run this once after cloning:

    git config core.hooksPath .githooks

From then on, Git checks the formatting, `flutter analyze` and `flutter test`
before each push, and stops the push if anything fails. GitHub runs the same
script on every pull request and every push to `main`.

## iPhone

Building needs a Mac. It hasn't been tried on an iPhone yet.

## License

Free for personal and other noncommercial use, under the
[PolyForm Noncommercial License](LICENSE.md). Commercial use isn't allowed.

The Bluetooth library, flutter_blue_plus, has its own license, which also needs
a paid license for commercial use.
