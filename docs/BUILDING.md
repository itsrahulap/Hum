# Building and releasing

## Requirements

- Flutter 3.50.1 (stable), which includes Dart
- Android SDK and JDK 17
- An Android 10+ phone or emulator

## Run

```sh
flutter pub get
flutter run
```

## Check

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-fatal-infos
flutter test
```

## Release APK

```sh
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Signing

Do not commit a keystore. Git ignores `android/key.properties` and keystore files.

Local release builds use your key when `android/key.properties` exists (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`), and the debug key otherwise. If you publish your own fork, change the `applicationId`.

The workflow reads one repository secret, `ANDROID_KEYSTORE_BASE64`: a keystore with password `android` and key alias `androiddebugkey`. Create it once and back it up:

```sh
keytool -genkeypair -keystore ~/hum-release.keystore -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 4096 -validity 10000 -dname CN=Hum
base64 -i ~/hum-release.keystore | gh secret set ANDROID_KEYSTORE_BASE64
```

Because the password is fixed, anyone who gets the file can sign as you, so keep it private. Without the secret, the build still works but signs with a temporary key that changes every run, so people must uninstall before updating.

## Releases

`.github/workflows/ci.yml` builds an APK for each processor type on every pull request. Every push to `main` also publishes them as a GitHub release.

The version is the first two numbers of `version` in `pubspec.yaml` followed by the workflow run number, for example `1.0.7`.
