# Ihkam command reference

Run these commands from the repository root, where `pubspec.yaml` lives. Replace quoted placeholders such as `'DEVICE_ID'` with a value from the relevant list command. This project targets Android and iOS. iOS builds require macOS and Xcode.

## 1. Set up a development machine

```sh
flutter --version
dart --version
flutter doctor -v
flutter pub get
flutter devices
```

Use a Flutter SDK whose bundled Dart version satisfies the constraint in [pubspec.yaml](pubspec.yaml). Install the Android SDK through Android Studio. If Flutter reports unaccepted Android SDK licenses, review them with:

```sh
flutter doctor --android-licenses
```

Start an Android emulator using an ID from the list:

```sh
flutter emulators
flutter emulators --launch 'EMULATOR_ID'
flutter devices
```

On macOS, inspect the available iOS runtimes and open Simulator:

```sh
xcodebuild -version
xcrun simctl list runtimes
xcrun simctl list devices available
open -a Simulator
flutter devices
```

To boot a specific available iOS simulator, use its UUID:

```sh
xcrun simctl boot 'SIMULATOR_UUID'
xcrun simctl bootstatus 'SIMULATOR_UUID' -b
```

## 2. Run and debug the app

```sh
flutter run
flutter run -d 'DEVICE_ID'
flutter logs -d 'DEVICE_ID'
```

During `flutter run`, press `r` for hot reload, `R` for hot restart, `q` to quit, or `h` for more shortcuts. Open the DevTools URL printed in the terminal to inspect rendering and performance. Use a physical device for profile and release mode.

```sh
flutter run --profile -d 'DEVICE_ID'
flutter run --release -d 'DEVICE_ID'
```

After changing a platform display name, rebuild and rerun the app so the launcher label picks up the native change.

## 3. Format and analyze

```sh
dart format lib
flutter analyze
```

For a repeatable CI check, restore the committed dependency versions and check formatting without rewriting files:

```sh
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib
flutter analyze --no-pub
```

Before release, test a fresh installation in airplane mode on both platforms. Open pages 1, 2, 3, 42, and 604 and record any blank pages or missing glyphs. See [PLAN.md](PLAN.md) for the print-reference checks.

## 4. Manage dependencies

```sh
flutter pub deps
flutter pub outdated
flutter pub add 'PACKAGE_NAME'
flutter pub add --dev 'PACKAGE_NAME'
flutter pub remove 'PACKAGE_NAME'
flutter pub upgrade
```

Run the add, remove, and upgrade commands when intentionally changing dependencies. Review the resulting `pubspec.yaml` and `pubspec.lock` changes together. Ihkam pins the Mushaf renderer, so a renderer upgrade requires an explicit version change and a repeat of the sample-page checks.

## 5. Build and install local artifacts

Android debug APK:

```sh
flutter build apk --debug
adb devices
adb -s 'ADB_SERIAL' install -r build/app/outputs/flutter-apk/app-debug.apk
```

Use the serial from `adb devices`. The `-r` flag reinstalls the APK over an existing install and keeps its data when the signing key matches.

iOS simulator build and installation on a booted simulator:

```sh
flutter build ios --simulator --debug
xcrun simctl install 'SIMULATOR_UUID' build/ios/iphonesimulator/Runner.app
```

For a connected iPhone, select a development team in Xcode and use `flutter run -d 'DEVICE_ID'`.

## 6. Build and distribute a release

### Local release workflow (`scripts/release.sh`)

To bump the version, run checks (`flutter pub get`, `flutter analyze --no-pub`, `flutter test`), and package release artifacts for all channels into `dist/v<version>/`:

```sh
# Build current version for Android channels (Telegram, APKPure, Google Play)
./scripts/release.sh

# Bump patch version, run checks, build Android, and commit + tag
./scripts/release.sh --bump patch --commit

# Set an explicit version and include iOS IPA (macOS + Xcode signing)
./scripts/release.sh --version 1.0.1+2 --ios --commit
```

Available flags:
- `--bump <patch|minor|major|build>` — increment `version:` in `pubspec.yaml`
- `--version <X.Y.Z+N>` — set an explicit version in `pubspec.yaml`
- `--ios` — also build the iOS `.ipa` on macOS
- `--no-split` — skip `--split-per-abi` APKs
- `--skip-checks` — skip `flutter analyze` and `flutter test`
- `--commit` — commit `pubspec.yaml` and create an annotated git tag `v<version>`

Each run outputs `Ihkam-v<version>-universal.apk`, per-ABI APKs (`-arm64-v8a.apk`, `-armeabi-v7a.apk`, `-x86_64.apk`) for Telegram/APKPure, `Ihkam-v<version>.aab` for Google Play, optional `Ihkam-v<version>.ipa` for TestFlight/App Store, `SHA256SUMS.txt`, and `RELEASE_NOTES.txt`.

Set the release version in `pubspec.yaml`, for example `version: 1.0.0+1`. The portion before `+` is the user-visible version. Increment the build number for each store upload. Flutter also accepts `--build-name` and `--build-number` on build commands.

Before the first store build, register permanent Android and iOS app IDs. The generated IDs still use `com.example`. Configure the Android upload key in Gradle and configure the Apple team, bundle identifier, and signing in Xcode. The current Android release build configuration uses the debug key, so it needs upload signing before publishing to Google Play. Keep signing keys and passwords out of Git.

### Android

After configuring upload signing, build an app bundle for Google Play:

```sh
flutter build appbundle --release
ls -lh build/app/outputs/bundle/release/
```

Upload the `.aab` in Play Console. Start with the internal testing track and promote the verified build. For distribution outside Google Play, build an APK instead:

```sh
flutter build apk --release
ls -lh build/app/outputs/flutter-apk/
```

[Flutter Android signing and release guide](https://docs.flutter.dev/deployment/android)

### iOS

Open the workspace for initial signing setup, then build the archive and IPA:

```sh
open ios/Runner.xcworkspace
flutter build ipa --release
ls -lh build/ios/archive/ build/ios/ipa/
```

Upload the signed build through Xcode Organizer or Transporter. Test it in TestFlight before selecting it for App Store review. If Xcode exported an `ExportOptions.plist`, reuse those settings with:

```sh
flutter build ipa --release --export-options-plist='PATH_TO_EXPORT_OPTIONS_PLIST'
```

[Flutter iOS signing and release guide](https://docs.flutter.dev/deployment/ios)

## 7. Troubleshoot and maintain the toolchain

Capture the exact failure with verbose output:

```sh
flutter doctor -v
flutter run -d 'DEVICE_ID' --verbose
flutter build apk --debug --verbose
flutter build ios --simulator --debug --verbose
```

If an Android emulator reports a missing system image, repair or recreate it in Android Studio’s Device Manager. If Xcode reports no simulator destination, install a compatible iOS runtime in Xcode and rerun `xcrun simctl list devices available`. A stalled first Android build can also be waiting for the Gradle distribution download. Check the verbose output and network access before retrying.

If generated build files are stale, clear them and fetch dependencies again:

```sh
flutter clean
flutter pub get
flutter analyze
```

For a planned Flutter SDK update, update through the tool that installed your SDK, then rerun `flutter doctor -v`, the checks, and both platform builds. See the [Flutter CLI reference](https://docs.flutter.dev/reference/flutter-cli) for additional commands.


flutter run --release -d 00008110-00155852147B601E

  