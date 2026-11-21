# Nexbyte — Start here

## 1. Install tools
Flutter (stable), JDK 17, Android SDK (Android Studio installs it). Check with `flutter doctor`.

## 2. Create the Android project and apply Nexbyte's native code
Run once from this folder:

    bash tools/setup_android.sh                                   # macOS / Linux / Git Bash
    powershell -ExecutionPolicy Bypass -File tools\setup_android.ps1   # Windows

This runs `flutter create` (org `io.nexbyte`), removes the default MainActivity and copies
`android_overlay/` into `android/` (Kotlin engine bridge, manifest, Gradle, icons).

## 3. Run
    flutter pub get
    flutter analyze
    flutter test
    flutter run        # use a real phone or an emulator with Google APIs

## 4. Things to set before publishing
- `lib/core/app_config.dart` -> `repoOwner = 'YOUR_GITHUB_NAME'`
- `LICENSE` -> replace with the official GPL-3.0 text
- `README.md` -> replace `OWNER` in the clone URL
- Signing + release: `docs/RELEASING.md`

## 5. If something does not compile (read this)
This source was written without a compiler available, so small fixes may be needed.
Paste the exact error to your assistant. The most likely spots:

- **Gradle: `kotlinOptions` error** (newer Kotlin plugin): in `android/app/build.gradle.kts`
  delete the `kotlinOptions { ... }` block and add at the bottom:
  `kotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }`
- **Gradle: generated project uses Groovy (`build.gradle`)**: delete `android/app/build.gradle`
  (keep our `build.gradle.kts`) or move the `dependencies`, `packaging` and `signingConfigs`
  parts into it.
- **Kotlin: unresolved reference in `EngineBridge.kt`** (`YoutubeDL.getInstance().version(...)`,
  `updateYoutubeDL`, `UpdateChannel.STABLE`): the youtubedl-android API changes between versions.
  The version is set in `android/app/build.gradle.kts` (`val youtubedl = "0.18.1"`); check the
  newest one at https://central.sonatype.com and adjust the call names to that version.
- **Dependency not found**: confirm `mavenCentral()` is in `android/build.gradle(.kts)` repositories.
- **Riverpod / go_router major versions**: if `pub get` picks versions that break the code,
  keep the versions in `pubspec.yaml` (they are pinned to compatible majors).

## 6. Optional
- Inter font: see `assets/fonts/README.md`.
- Add Instagram / Facebook: see `CONTRIBUTING.md`.
