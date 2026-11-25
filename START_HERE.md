# Nexbyte — Start here

## 1. Install tools

Flutter (stable), JDK 17 and Android SDK (Android Studio installs it). Check with `flutter doctor`.

## 2. Create the Android project and apply Nexbyte's native code

Run once from this folder:

```sh
bash tools/setup_android.sh                                        # macOS / Linux / Git Bash
powershell -ExecutionPolicy Bypass -File tools\setup_android.ps1    # Windows
```

It runs `flutter create` (org `io.nexbyte`), removes the default MainActivity and copies
`android_overlay/` into `android/` (Kotlin engine bridge, manifest, Gradle, icons).

## 3. Run

```sh
flutter pub get
flutter analyze
flutter test
flutter run        # use a real phone or an emulator with Google APIs
```

## 4. Configuration and project files

- `lib/core/app_config.dart` — `repoOwner = 'pabitra-senpai'` and `repoName = 'Nexbyte'` are already set,
  so the in-app update check is enabled. **If you fork**, change these to your own repository.
- `LICENSE` — the project is licensed under GPL-3.0; keep it (and `NOTICE`) when forking.
- `README.md` — download and update links point to `pabitra-senpai/Nexbyte`; change them for a fork.
- `CHANGELOG.md` — release notes, newest version first. Add a new section at the top when you publish.
- `whatsnew.txt` — the notes shown in the app's update screen (max 10 lines starting with `- `).
- Signing and publishing: [docs/RELEASING.md](docs/RELEASING.md).

## 5. If something does not compile

The most likely spots, with their fixes:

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

If a different error shows up, paste the exact message to your assistant.

## 6. Optional

- Fonts: Sora and Manrope — see [assets/fonts/README.md](assets/fonts/README.md).
- Add a new site: see [CONTRIBUTING.md](CONTRIBUTING.md).
