# Building Next Terminal

## Requirements

| Target | Needs |
| --- | --- |
| All | [Flutter](https://docs.flutter.dev/get-started/install) **3.50+** (stable) |
| Windows | Windows 10 1809+ and Visual Studio 2022 with *Desktop development with C++* |
| Linux | `clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libstdc++-12-dev` |
| Android | Android SDK (Android Studio or command-line tools), JDK 17+ |

Check your setup with `flutter doctor`.

## Run in debug mode

```bash
flutter pub get
flutter run -d windows     # on Windows
flutter run -d linux       # on Linux
flutter run -d <device-id> # Android phone with USB debugging enabled
```

## Release builds

```bash
# Windows -> build/windows/x64/runner/Release/
flutter build windows --release

# Linux -> build/linux/x64/release/bundle/
flutter build linux --release

# Android -> build/app/outputs/flutter-apk/
flutter build apk --release                  # one universal APK
flutter build apk --release --split-per-abi  # smaller APK per CPU type
```

The Windows and Linux outputs are folders: copy the whole folder, not only the
executable.

## proot binaries (Android)

The Linux environment needs Android builds of proot. They are committed in
`android/app/src/main/jniLibs/`, so nothing has to be done for a normal build.
To update them (Linux or WSL, needs `curl ar tar xz sha256sum patchelf`):

```bash
./scripts/fetch_proot.sh
```

## Signing Android builds

Without a signing key, release APKs are signed with the Android debug key. They
install fine, but every machine (and every CI run) has a different debug key,
so Android refuses to install a new build over an old one ("App not
installed"). Uninstall the old version first, or set up your own key once:

1. Create a keystore (keep it and its passwords safe; you need the same key
   for every future update):

   ```bash
   keytool -genkey -v -keystore ~/next-terminal.jks -keyalg RSA \
     -keysize 2048 -validity 10000 -alias next-terminal
   ```

2. **Local builds:** create `android/key.properties` (ignored by git):

   ```properties
   storeFile=/home/you/next-terminal.jks
   storePassword=...
   keyAlias=next-terminal
   keyPassword=...
   ```

3. **GitHub Actions:** add these repository secrets
   (*Settings → Secrets and variables → Actions*):

   | Secret | Value |
   | --- | --- |
   | `ANDROID_KEYSTORE_BASE64` | output of `base64 -w0 next-terminal.jks` |
   | `ANDROID_KEYSTORE_PASSWORD` | keystore password |
   | `ANDROID_KEY_ALIAS` | `next-terminal` |
   | `ANDROID_KEY_PASSWORD` | key password |

## Continuous integration

[`.github/workflows/build.yml`](../.github/workflows/build.yml) runs
`flutter analyze` and `flutter test`, then builds Windows, Linux and Android
in parallel. It runs:

- manually (*Actions → Build → Run workflow*),
- on pull requests and pushes to `main`,
- on tags `v*`, which also creates a GitHub release with all files attached:

  ```bash
  git tag v1.0.0
  git push origin v1.0.0
  ```

A full run uses roughly 15–25 minutes of Actions time (the Windows job counts
double on private repositories). Public repositories build for free.

## Tests

```bash
flutter analyze
flutter test
```
