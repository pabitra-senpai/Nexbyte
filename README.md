<div align="center">

<img src="docs/icon.png" alt="Nexbyte app icon" width="88" height="88" />

# Nexbyte

### Paste a link. Get the file.

**An open-source Android app that saves videos, audio, images and thumbnails from share links — entirely on your phone, powered by yt-dlp.**

[![Latest release](https://img.shields.io/github/v/release/pabitra-senpai/Nexbyte?style=for-the-badge&color=FB2640&logo=github)](https://github.com/pabitra-senpai/Nexbyte/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/pabitra-senpai/Nexbyte/total?style=for-the-badge&color=FB2640)](https://github.com/pabitra-senpai/Nexbyte/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/pabitra-senpai/Nexbyte/ci.yml?style=for-the-badge&label=CI&logo=github)](https://github.com/pabitra-senpai/Nexbyte/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/license-GPL--3.0-FB2640?style=for-the-badge)](LICENSE)
[![Android](https://img.shields.io/badge/Android-7.0%2B-FB2640?style=for-the-badge&logo=android&logoColor=white)](https://github.com/pabitra-senpai/Nexbyte/releases/latest)

[![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev/)
[![Kotlin](https://img.shields.io/badge/Kotlin-A97BFF?style=for-the-badge&logo=kotlin&logoColor=white)](https://kotlinlang.org/)
[![SQLite](https://img.shields.io/badge/SQLite-07405E?style=for-the-badge&logo=sqlite&logoColor=white)](https://www.sqlite.org/)
[![yt-dlp](https://img.shields.io/badge/yt--dlp-FF2640?style=for-the-badge)](https://github.com/yt-dlp/yt-dlp)

[![Download APK](https://img.shields.io/badge/Download-APK-FB2640?style=for-the-badge&logo=android&logoColor=white)](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-arm64-v8a.apk)

</div>

---

<a id="contents"></a>
## Contents

- [Overview](#overview)
- [Features](#features)
- [Supported sites](#supported-sites)
- [Tech stack](#tech-stack)
- [Installation](#installation)
- [Usage](#usage)
- [Screenshots](#screenshots)
- [Configuration](#configuration)
- [Project layout](#project-layout)
- [Tests](#tests)
- [Documentation](#documentation)
- [Contributing](#contributing)
- [License](#license)

---

<a id="overview"></a>
## Overview

Nexbyte takes a link you pasted or shared from another app, lets you pick a format and quality, then downloads the file in the background and stores it in `Download/Nexbyte`. There is no server and no account: link resolution and downloading happen on the device through [yt-dlp](https://github.com/yt-dlp/yt-dlp), bundled via [youtubedl-android](https://github.com/JunkFood02/youtubedl-android). The app only reaches out to the site you are downloading from, and to GitHub for update checks and the pages under **Settings → About**.

| | |
|---|---|
| **Platform** | Android 7.0+ (API 24), 64-bit and 32-bit builds |
| **Client** | Flutter app written in Dart, with a Kotlin native engine bridge |
| **Engine** | yt-dlp + FFmpeg, updated from within the app |
| **Storage** | SQLite for the Library and queue, SharedPreferences for settings |
| **Output** | `Download/Nexbyte`, or a folder you pick yourself |
| **Privacy** | No account, no ads, no analytics, no tracking |
| **License** | GPL-3.0 · free and open source |

```text
  Share / paste a link
          │
          ▼
  Platform handler ──► yt-dlp metadata (size, formats, subtitles)
          │
          ▼
  Format screen ──► download request ──► native Kotlin bridge
                                              │
                                              ▼
                              background download + notification
                                              │
                                              ▼
                    MediaStore ──► Download/Nexbyte ──► Library (SQLite)
```

---

<a id="features"></a>
## Features

### Downloading

- Video with a choice of quality, audio as M4A or MP3, images and thumbnails.
- YouTube playlists and channels: choose the videos you want and download them together, each in its own quality.
- Optional subtitles embedded in the video or saved separately as `.srt` — 18 languages to choose from, including Bengali, Hindi, Urdu and Arabic. The same switch works for a whole playlist.
- Size estimate before you start, plus live speed and time left while downloading.
- Asks before a download could cost you: a confirmation for large downloads on mobile data (a playlist of 20 or more videos always asks) and when the phone is nearly full.

### Queue and library

- Pause, resume, cancel with Undo, retry, and retry all failed downloads at once.
- Downloads keep running in the background with a progress notification, even after you leave the app.
- Built-in Library with search, filters, sorting, open, share and delete.
- Built-in player for video and audio: skip 10 seconds, seek bar, screen stays on.
- Tap a running download for a large preview with live progress, speed and time left.
- Home can offer a link you just copied with one tap — turn this off in Settings.
- Works on tablets and in landscape, with screen-reader labels and large-font support.
- Select several files to share or delete together; files removed outside the app are marked "File missing".
- Settings for default quality, number of simultaneous downloads and Wi-Fi only.
- A download interrupted by a dropped connection is retried automatically up to 3 times with increasing delays (can be turned off).
- Back up and restore your settings and Library list to a file you keep yourself.
- Library and queue live in a small SQLite database. Upgrading from an older version imports the old lists automatically and keeps the old copy.

### Updates

- Self-updates from GitHub Releases, with SHA-256 verification of the downloaded APK.
- "Later" on the update screen, and a switch to turn automatic checks off.
- One tap to update the yt-dlp engine when a site changes.

### Limits

- Playlists and channels are cut at the first 200 videos to stay fast.
- Private, age-restricted, login-only or region-blocked videos cannot be downloaded. Nexbyte does not sign in to any site and never bypasses DRM or region blocks.
- Subtitles are saved only where the site provides them, in the languages you choose. For a playlist, the languages set in Settings are used for every video.
- A whole playlist has no known total size in advance, so the phone-space check uses a rough estimate and the mobile-data check is based on the number of videos.

---

<a id="supported-sites"></a>
## Supported sites

| Site | Status |
|---|---|
| YouTube (videos, Shorts, playlists, channels) | Supported |
| Instagram (reels, videos, photos, carousels — public posts) | Supported |
| Facebook (videos, Reels, Watch, `fb.watch` links — public videos) | Supported |
| Pinterest (video pins, image pins, `pin.it` links — public pins) | Supported |
| Vimeo (videos, unlisted links, showcases and channels — public videos) | Supported |
| Dailymotion (videos, `dai.ly` links, playlists) | Supported |
| SoundCloud (tracks, sets, `on.soundcloud.com` links — audio only, public tracks) | Supported |
| TikTok (videos, `vm.tiktok.com` short links, a person's videos — public videos) | Supported |
| Reddit (video posts, share links, `redd.it` links — public posts) | Supported |
| Twitch (past broadcasts, clips, collections — live streams not yet) | Supported |
| Bilibili (videos, `b23.tv` links, series parts, lists — lower qualities without a login) | Supported |
| X / Twitter (videos and GIFs, `t.co` links — public posts) | Supported |
| Threads (public video posts) | Supported |
| Snapchat (Spotlight, public stories, `snapchat.com/t` links) | Supported |
| LinkedIn (public video posts, `lnkd.in` links) | Supported |
| Any other site that yt-dlp supports | Best effort |

Sites in the table have their own handler for link cleanup and site-specific arguments. Every other `http`/`https` link is passed to yt-dlp unchanged: if yt-dlp knows the site, it downloads; otherwise Nexbyte shows yt-dlp's own error. See [Project layout](#project-layout) for how to add a handler.

---

<a id="tech-stack"></a>
## Tech stack

| Layer | Technology | Used for |
|---|---|---|
| UI | Flutter, Dart, Material 3 | The whole app, custom design system in `lib/shared/widgets/` |
| State | flutter_riverpod | Screens, settings, download queue, library, updates |
| Navigation | go_router | Four tabs plus full-screen Format, Player, About and Welcome routes |
| Native | Kotlin, youtubedl-android, FFmpeg | Engine bridge, foreground service, notifications, MediaStore |
| Storage | sqflite, shared_preferences | Library and queue rows; settings and small flags |
| Media | video_player, MediaStore | Built-in player; saving and opening finished files |
| Integrity | crypto (SHA-256) | Verifying downloaded APKs before install |
| Tooling | GitHub Actions, Gradle, JDK 17 | CI checks, signed release APKs, checksums |

<a id="stats"></a>
### Repository stats

<div align="center">

[![Stars](https://img.shields.io/github/stars/pabitra-senpai/Nexbyte?style=for-the-badge&color=FB2640)](https://github.com/pabitra-senpai/Nexbyte/stargazers)
[![Forks](https://img.shields.io/github/forks/pabitra-senpai/Nexbyte?style=for-the-badge&color=FB2640)](https://github.com/pabitra-senpai/Nexbyte/network/members)
[![Open issues](https://img.shields.io/github/issues/pabitra-senpai/Nexbyte?style=for-the-badge&color=FB2640)](https://github.com/pabitra-senpai/Nexbyte/issues)
[![Contributors](https://img.shields.io/github/contributors/pabitra-senpai/Nexbyte?style=for-the-badge&color=FB2640)](https://github.com/pabitra-senpai/Nexbyte/graphs/contributors)
[![Top language](https://img.shields.io/github/languages/top/pabitra-senpai/Nexbyte?style=for-the-badge&color=FB2640)](https://github.com/pabitra-senpai/Nexbyte)

</div>

---

<a id="installation"></a>
## Installation

| Your phone | APK |
|---|---|
| Most phones (64-bit, 2017 and newer) | [nexbyte-arm64-v8a.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-arm64-v8a.apk) |
| Older 32-bit phones | [nexbyte-armeabi-v7a.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-armeabi-v7a.apk) |
| Emulator / x86 | [nexbyte-x86_64.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-x86_64.apk) |

All files and checksums are on the [Releases page](https://github.com/pabitra-senpai/Nexbyte/releases/latest). Not sure which one to pick? Use `arm64-v8a`.

1. Tap the download button above on your phone.
2. Open the downloaded APK. If Android asks, allow **Install unknown apps** for your browser.
3. Tap **Install**, then open Nexbyte.

Verify a download if you want to:

```sh
sha256sum nexbyte-arm64-v8a.apk
```

Compare the result with `SHA256SUMS.txt` on the [Releases page](https://github.com/pabitra-senpai/Nexbyte/releases/latest). The in-app updater performs this check automatically. To follow releases outside the app, add the repository to [Obtainium](https://github.com/ImranR98/Obtainium).

> **Upgrading from an early test build?** Those builds used a temporary signing key. Uninstall the old version once before installing the current release — otherwise Android will refuse the update. Releases from the official key install over each other normally.

---

<a id="usage"></a>
## Usage

```text
Copy a link, or Share it to Nexbyte
  → choose Video / Audio / Image
  → pick the quality (subtitles and file naming are optional)
  → download runs in the background with a live notification
  → the file appears in Download/Nexbyte and in the Library tab
```

- Tap a download while it runs to see a large preview with progress, speed and time left.
- Pause, resume or cancel from the Downloads tab or the notification; a cancelled download can be undone.
- Open finished files in the built-in player, or share and delete them from the Library.
- Change the default quality, simultaneous downloads, Wi-Fi only, subtitle languages, theme, backup and update behaviour in **Settings**.

---

<a id="screenshots"></a>
## Screenshots

Screenshots are not bundled in this repository yet, so none are shown here. To add them, place `docs/home.png`, `docs/format.png` and `docs/downloads.png` in the repo, then replace the placeholder below with real images:

<!--
<p align="center">
  <img src="docs/home.png" width="31%" alt="Home">
  <img src="docs/format.png" width="31%" alt="Choosing a format">
  <img src="docs/downloads.png" width="31%" alt="Downloads">
</p>
-->

---

<a id="configuration"></a>
## Configuration

| File | What it controls |
|---|---|
| `lib/core/app_config.dart` | App name, fallback version, GitHub owner/repository and the derived release/raw URLs. **If you fork, change `repoOwner` and `repoName` to your own repository** — the in-app update check is disabled while the owner is `OWNER`. |
| `pubspec.yaml` | Version, dependencies, bundled assets and fonts. |
| `whatsnew.txt` | Notes for the next release and the in-app update screen (up to 10 lines starting with `- `). Write it before you push. |
| `CHANGELOG.md` | Release history, newest first. Add a section only **after** a release succeeded, using the real version from the Releases page — never guess it. |
| `README.md` | Badge URLs, download links and release links; update these when forking. |
| `LICENSE`, `NOTICE` | GPL-3.0 and third-party notices — keep both when forking. |
| `android_overlay/` | Native Android source, manifest, Gradle and icons. `android/` is generated by `tools/setup_android.sh` and is not committed, so native edits always go here. |

See [START_HERE.md](START_HERE.md) for the full local setup and [docs/RELEASING.md](docs/RELEASING.md) for signing and publishing.

---

<a id="project-layout"></a>
## Project layout

```text
lib/
  core/               theme, router, utils, config, error log, backup
  data/
    platforms/        one handler per website; generic fallback last
    engine/           Dart side of the yt-dlp method/event channels
    models/           media, download and library models
    repositories/     settings, updates, docs, record_store.dart (SQLite)
  features/           home, format, downloads, library, player, settings, onboarding
  shared/widgets/     reusable UI: cards, sheets, buttons, glass, navigation
android_overlay/      native Android code (Kotlin), manifest, icons, Gradle, Kotlin tests
test/                 Dart unit and widget tests
integration_test/     smoke test
tools/                Android setup scripts and code generators
docs/                 release guide, policies, app icon
```

**How it fits together:** the Dart side (Riverpod for state, go_router for screens) asks the native side over the method channel `nexbyte/engine` to run yt-dlp. Progress comes back on `nexbyte/progress`, network changes on `nexbyte/network`, and a foreground service keeps downloads alive. Finished files are saved with MediaStore to `Download/Nexbyte` or a folder you pick.

To add site-specific handling, create `<site>_handler.dart` in `lib/data/platforms/`, add it to `platform_registry.dart` (before the generic fallback, which stays last) and set `enabled => true`. No UI changes are needed; sites without a handler already work through `generic_handler.dart`.

---

<a id="tests"></a>
## Tests

```sh
flutter analyze                                   # static checks
flutter test                                      # Dart unit and widget tests (test/)
cd android && ./gradlew :app:testDebugUnitTest    # Kotlin unit tests, after setup_android.sh
```

`flutter analyze` and `flutter test` run on every push and pull request through [CI](.github/workflows/ci.yml), together with a debug build and the Kotlin unit tests. The Kotlin tests cover pure logic the Dart tests cannot reach — file naming, temporary-file patterns and the foreground-service start decision. Behaviour that needs a real phone, such as the foreground service and MediaStore saving, has to be checked on a device.

---

<a id="documentation"></a>
## Documentation

- [Start here](START_HERE.md) — tools, native Android setup, configuration and build troubleshooting
- [Contributing](CONTRIBUTING.md) — how to propose code changes and add sites
- [Releasing](docs/RELEASING.md) — signing keys and publishing
- [Changelog](CHANGELOG.md) — what changed in each release
- [Help](docs/HELP.md) · [Privacy](docs/PRIVACY.md) · [Terms](docs/TERMS.md)

<details>
<summary>A download or a link stopped working?</summary>

Sites change often. Open **Settings → Update yt-dlp** and tap it to update yt-dlp, then try again.

</details>

<details>
<summary>"Taking too long" on a link?</summary>

Check your connection and tap **Retry**. Very large playlists and channels are cut at 200 videos to stay fast.

</details>

<details>
<summary>Where are my files?</summary>

In `Download/Nexbyte` on your phone, and in the **Library** tab of the app.

</details>

<details>
<summary>The download notification disappeared or downloads stop when I leave the app?</summary>

Some phone makers stop background apps to save battery. Allow notifications for Nexbyte and set its battery use to **Unrestricted** (or "No restrictions") in Android's app settings. Paused or interrupted downloads can be resumed from the **Downloads** tab.

</details>

<details>
<summary>The file name has "(1)" at the end?</summary>

Nexbyte never overwrites a file. If a file with the same name already exists in `Download/Nexbyte`, the new one is saved as `name (1).ext`, then `name (2).ext`, and so on.

</details>

<details>
<summary>Android says the app is blocked or unknown?</summary>

Nexbyte is installed from GitHub, not the Play Store. Allow **Install unknown apps** for the browser or file manager you used, then open the APK again.

</details>

<details>
<summary>A video is private, age-restricted or blocked in my country?</summary>

Nexbyte cannot sign in for you. It shows a short message explaining why the link cannot be downloaded.

</details>

**Privacy in short:** no account, no ads, no analytics. Clipboard suggestion is optional and the text stays in memory only. Links go to the site you are downloading from; the app also talks to GitHub for updates and About pages. Settings stay in Android preferences, and the Library and queue in a local database. Android cloud backup is off by default — use **Settings → Backup & logs** to export a file yourself. The on-device error log hides web links and is never sent automatically. Full details: [docs/PRIVACY.md](docs/PRIVACY.md).

---

<a id="contributing"></a>
## Contributing

Bug reports and ideas are welcome — [open an issue](https://github.com/pabitra-senpai/Nexbyte/issues). For code changes, read [CONTRIBUTING.md](CONTRIBUTING.md) first. New sites need a handler in `lib/data/platforms/` and one line in `platform_registry.dart`; no UI work is required.

---

<a id="license"></a>
## License

Copyright (C) 2026 pabitra-senpai. Nexbyte is free software under the [GNU General Public License v3.0](LICENSE), or at your option any later version. You may use, study, change and share it as long as your changes are shared under the same license.

Third-party software (yt-dlp, youtubedl-android, FFmpeg, Flutter and the fonts) keeps its own license. See [NOTICE](NOTICE).

> Download only content you own or have permission to download, and respect each site's terms and your local copyright law. Nexbyte does not host or distribute content and does not circumvent DRM.

---

<div align="center">

<sub>Built with Flutter &amp; Kotlin · Powered by <a href="https://github.com/yt-dlp/yt-dlp">yt-dlp</a> · <a href="LICENSE">GPL-3.0</a></sub>

<sub><a href="#contents">↑ Back to top</a></sub>

</div>
