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

Release builds use your key when `android/key.properties` exists, and the debug key otherwise. Do not distribute a debug-signed APK.

Create a keystore once, outside the project. Use letters and digits in the password, and give the key the same password as the store:

```sh
keytool -genkeypair -v -keystore ~/hum-release.jks -alias hum -keyalg RSA -keysize 4096 -validity 10000
```

Back up the file and password. If you lose either, you cannot update installed copies of the app.

For local release builds, create `android/key.properties`:

```properties
storeFile=/absolute/path/to/hum-release.jks
storePassword=your-password
keyAlias=hum
keyPassword=your-password
```

Git ignores this file and keystores. If you publish your own fork, change the `applicationId`.

## Automation

| Workflow | Runs on | Does |
|---|---|---|
| `ci.yml` | pushes to `main`, pull requests | format check, analyze, test, debug APK (kept 7 days) |
| `release.yml` | tags starting with `v` | the same checks, a signed APK and a GitHub release with its SHA-256 |

The release workflow needs four repository secrets. With the [GitHub CLI](https://cli.github.com):

```sh
base64 -i ~/hum-release.jks | gh secret set KEYSTORE_BASE64
gh secret set STORE_PASSWORD
gh secret set KEY_ALIAS --body hum
gh secret set KEY_PASSWORD
```

## Publishing a release

1. In `pubspec.yaml`, set the new `version` and raise the number after `+`. Android rejects an update whose number is not higher.
2. Add a `## x.y.z - date` section to `CHANGELOG.md`. It becomes the release notes.
3. Merge to `main` and wait for CI to pass.
4. Tag that commit and push the tag:

```sh
git tag v1.0.0
git push origin v1.0.0
```

If the workflow fails, no release is published. Fix the cause, then delete the tag and create it again.
