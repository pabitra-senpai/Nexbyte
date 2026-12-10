<div align="center">

<img src="docs/banner.png" alt="Nexbyte: paste a link, get the file" width="100%" />

<p><b>An open-source Android app that saves videos, audio, images and thumbnails from share links.<br>Everything happens on your phone, powered by yt-dlp.</b></p>

<br>

<a href="https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-arm64-v8a.apk">
  <img src="docs/download-button.svg" alt="Download APK" height="68" />
</a>

<sub><a href="#installation">Other devices</a> · <a href="https://github.com/pabitra-senpai/Nexbyte/releases">All releases</a></sub>

<br>

[![Release](https://img.shields.io/github/v/release/pabitra-senpai/Nexbyte?style=flat-square&color=FB2640&labelColor=111111)](https://github.com/pabitra-senpai/Nexbyte/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/pabitra-senpai/Nexbyte/total?style=flat-square&color=FB2640&labelColor=111111)](https://github.com/pabitra-senpai/Nexbyte/releases)
[![Stars](https://img.shields.io/github/stars/pabitra-senpai/Nexbyte?style=flat-square&color=FB2640&labelColor=111111)](https://github.com/pabitra-senpai/Nexbyte/stargazers)
[![CI](https://img.shields.io/github/actions/workflow/status/pabitra-senpai/Nexbyte/ci.yml?style=flat-square&label=CI&labelColor=111111)](https://github.com/pabitra-senpai/Nexbyte/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/license-GPL--3.0-FB2640?style=flat-square&labelColor=111111)](LICENSE)
[![Android](https://img.shields.io/badge/Android-7.0%2B-FB2640?style=flat-square&logo=android&logoColor=white&labelColor=111111)](https://github.com/pabitra-senpai/Nexbyte/releases/latest)
[![Flutter](https://img.shields.io/badge/Flutter-Dart%20%2B%20Kotlin-FB2640?style=flat-square&logo=flutter&logoColor=white&labelColor=111111)](https://flutter.dev)

</div>

> [!IMPORTANT]
> **Nexbyte is still under development.** The app is not complete yet and work is ongoing: several UI and UX improvements are still pending, so some screens may look or behave unfinished. Progress is tracked in the [UI/UX checklist](docs/UI-UX-CHECKLIST.md). Found a problem? [Open an issue](https://github.com/pabitra-senpai/Nexbyte/issues).

<p align="center">
  <a href="#overview">Overview</a> ·
  <a href="#features">Features</a> ·
  <a href="#supported-sites">Sites</a> ·
  <a href="#installation">Install</a> ·
  <a href="#usage">Usage</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="#development">Development</a> ·
  <a href="#contributing">Contributing</a> ·
  <a href="#license">License</a>
</p>

---

<a id="overview"></a>
## Overview

Nexbyte takes a link you pasted or shared from another app, lets you pick a format and quality, then downloads the file in the background into `Download/Nexbyte`. There is no server and no account. Link resolution and downloading run on the device through [yt-dlp](https://github.com/yt-dlp/yt-dlp), bundled via [youtubedl-android](https://github.com/JunkFood02/youtubedl-android). The app only contacts the site you download from, and GitHub for update checks and the pages under **Settings → About**.

| | |
|---|---|
| **Platform** | Android 7.0+ (API 24), 64-bit and 32-bit builds |
| **Client** | Flutter (Dart) with a Kotlin native engine bridge |
| **Engine** | yt-dlp + FFmpeg, updatable from inside the app |
| **Storage** | SQLite for Library and queue, SharedPreferences for settings |
| **Output** | `Download/Nexbyte`, or a folder you choose |
| **Privacy** | No account, no ads, no analytics, no tracking |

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

**Downloading**

- Video in your choice of quality, audio as M4A or MP3, images and thumbnails.
- YouTube playlists and channels: pick the videos you want and download them together, each in its own quality.
- Subtitles embedded in the video or saved as `.srt`, in 18 languages including Bengali, Hindi, Urdu and Arabic. The same switch works for a whole playlist.
- Size estimate before you start, then live speed and time left.
- Asks before a download could cost you: large downloads on mobile data (playlists of 20+ videos always ask) and when the phone is nearly full.

**Queue and Library**

- Pause, resume, cancel with Undo, retry, and retry all failed downloads at once.
- Downloads keep running in the background with a progress notification, even after you leave the app.
- Interrupted downloads retry automatically up to 3 times with increasing delays (can be turned off).
- Library with search, filters, sorting, open, share and delete. Select several files to share or delete together; files removed outside the app are marked "File missing".
- Built-in player for video and audio with 10-second skip, seek bar and screen-on while playing.
- Tap a running download for a large preview with live progress, speed and time left.
- One-tap suggestion for a link you just copied (can be turned off).
- Tablet and landscape layouts, screen-reader labels and large-font support.
- Back up and restore settings and the Library list to a file you keep yourself.

**Updates**

- Self-updates from GitHub Releases with SHA-256 verification of the downloaded APK.
- "Later" on the update screen, and a switch to turn automatic checks off.
- One tap to update the yt-dlp engine when a site changes.

**Limits**

- Playlists and channels are cut at the first 200 videos to stay fast.
- Private, age-restricted, login-only or region-blocked videos cannot be downloaded. Nexbyte never signs in to a site and never bypasses DRM or region blocks.
- Subtitles are saved only where the site provides them. For a playlist, the languages from Settings apply to every video.
- A playlist has no known total size in advance, so the free-space check uses a rough estimate and the mobile-data check is based on the number of videos.

---

<a id="supported-sites"></a>
## Supported sites

| Site | What works |
|---|---|
| YouTube | Videos, Shorts, playlists, channels |
| Instagram | Reels, videos, photos, carousels (public posts) |
| Facebook | Videos, Reels, Watch, `fb.watch` links (public videos) |
| TikTok | Videos, `vm.tiktok.com` links, a person's videos (public) |
| X / Twitter | Videos and GIFs, `t.co` links (public posts) |
| Reddit | Video posts, share links, `redd.it` links (public posts) |
| Pinterest | Video and image pins, `pin.it` links (public pins) |
| Vimeo | Videos, unlisted links, showcases, channels (public) |
| Dailymotion | Videos, `dai.ly` links, playlists |
| SoundCloud | Tracks, sets, `on.soundcloud.com` links (audio only, public) |
| Twitch | Past broadcasts, clips, collections (live streams not yet) |
| Bilibili | Videos, `b23.tv` links, series parts, lists (lower qualities without a login) |
| Threads | Public video posts |
| Snapchat | Spotlight, public stories, `snapchat.com/t` links |
| LinkedIn | Public video posts, `lnkd.in` links |
| Anything else yt-dlp supports | Best effort |

Sites in the table have their own handler for link cleanup and site-specific arguments. Every other `http`/`https` link is passed to yt-dlp unchanged: if yt-dlp knows the site it downloads, otherwise Nexbyte shows yt-dlp's own error.

---

<a id="installation"></a>
## Installation

| Your phone | APK |
|---|---|
| Most phones (64-bit, 2017 and newer) | [nexbyte-arm64-v8a.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-arm64-v8a.apk) |
| Older 32-bit phones | [nexbyte-armeabi-v7a.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-armeabi-v7a.apk) |
| Emulator / x86 | [nexbyte-x86_64.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-x86_64.apk) |

Not sure which one to pick? Use `arm64-v8a`.

1. Tap the download button at the top on your phone.
2. Open the downloaded APK. If Android asks, allow **Install unknown apps** for your browser.
3. Tap **Install**, then open Nexbyte.

To verify a download, compare `sha256sum nexbyte-arm64-v8a.apk` with `SHA256SUMS.txt` on the [Releases page](https://github.com/pabitra-senpai/Nexbyte/releases/latest). The in-app updater does this check automatically. To follow releases outside the app, add the repository to [Obtainium](https://github.com/ImranR98/Obtainium).

> **Upgrading from an early test build?** Those builds used a temporary signing key. Uninstall the old version once before installing the current release, otherwise Android will refuse the update. Releases from the official key install over each other normally.

---

<a id="usage"></a>
## Usage

```text
Copy a link, or Share it to Nexbyte
  → choose Video / Audio / Image
  → pick the quality (subtitles and file naming are optional)
  → the download runs in the background with a live notification
  → the file appears in Download/Nexbyte and in the Library tab
```

- Pause, resume or cancel from the Downloads tab or the notification. A cancelled download can be undone.
- Open finished files in the built-in player, or share and delete them from the Library.
- Default quality, simultaneous downloads, Wi-Fi only, subtitle languages, theme, backup and update behaviour are in **Settings**.

---

<a id="faq"></a>
## FAQ

<details>
<summary>A download or a link stopped working?</summary>

Sites change often. Open **Settings → Update yt-dlp**, tap it, then try again.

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
<summary>Downloads stop when I leave the app, or the notification disappears?</summary>

Some phone makers stop background apps to save battery. Allow notifications for Nexbyte and set its battery use to **Unrestricted** (or "No restrictions") in Android's app settings. Paused or interrupted downloads can be resumed from the **Downloads** tab.

</details>

<details>
<summary>The file name ends with "(1)"?</summary>

Nexbyte never overwrites a file. If the name already exists in `Download/Nexbyte`, the new file is saved as `name (1).ext`, then `name (2).ext`, and so on.

</details>

<details>
<summary>Android says the app is blocked or unknown?</summary>

Nexbyte is installed from GitHub, not the Play Store. Allow **Install unknown apps** for the browser or file manager you used, then open the APK again.

</details>

<details>
<summary>A video is private, age-restricted or blocked in my country?</summary>

Nexbyte cannot sign in for you. It shows a short message explaining why the link cannot be downloaded.

</details>

**Privacy in short:** no account, no ads, no analytics. The clipboard suggestion is optional and the text stays in memory only. Links go to the site you download from; the app also talks to GitHub for updates and About pages. Settings stay in Android preferences, and the Library and queue in a local database. Android cloud backup is off by default, so use **Settings → Backup & logs** to export a file yourself. The on-device error log hides web links and is never sent automatically. Full details: [docs/PRIVACY.md](docs/PRIVACY.md).

---

<a id="development"></a>
## Development

### Tech stack

| Layer | Technology | Used for |
|---|---|---|
| UI | Flutter, Dart, Material 3 | The whole app, with a custom design system in `lib/shared/widgets/` |
| State | flutter_riverpod | Screens, settings, download queue, library, updates |
| Navigation | go_router | Four tabs plus full-screen Format, Player, About and Welcome routes |
| Native | Kotlin, youtubedl-android, FFmpeg | Engine bridge, foreground service, notifications, MediaStore |
| Storage | sqflite, shared_preferences | Library and queue rows; settings and small flags |
| Media | video_player, MediaStore | Built-in player; saving and opening finished files |
| Integrity | crypto (SHA-256) | Verifying downloaded APKs before install |
| Tooling | GitHub Actions, Gradle, JDK 17 | CI checks, signed release APKs, checksums |

### Quick start

```sh
bash tools/setup_android.sh      # once: creates android/ and applies android_overlay/
flutter pub get
flutter analyze
flutter test
flutter run
```

On Windows use `tools\setup_android.ps1`. See [START_HERE.md](START_HERE.md) for the full setup and build troubleshooting.

### Project layout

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
docs/                 release guide, policies, images
```

**How it fits together:** the Dart side (Riverpod for state, go_router for screens) asks the native side over the method channel `nexbyte/engine` to run yt-dlp. Progress comes back on `nexbyte/progress`, network changes on `nexbyte/network`, and a foreground service keeps downloads alive. Finished files are saved with MediaStore to `Download/Nexbyte` or a folder you pick.

`android/` is generated and not committed, so native edits always go in `android_overlay/`.

**Adding a site:** create `<site>_handler.dart` in `lib/data/platforms/`, add it to `platform_registry.dart` before the generic fallback (which stays last) and set `enabled => true`. No UI changes are needed; sites without a handler already work through `generic_handler.dart`.

### Configuration

| File | What it controls |
|---|---|
| `lib/core/app_config.dart` | App name, fallback version, GitHub owner/repository and the derived release URLs. **If you fork, change `repoOwner` and `repoName`.** The in-app update check is disabled while the owner is `OWNER`. |
| `pubspec.yaml` | Version, dependencies, bundled assets and fonts. |
| `whatsnew.txt` | Notes for the next release and the in-app update screen (up to 10 lines starting with `- `). Write it before you push. |
| `CHANGELOG.md` | Release history, newest first. Add a section only **after** a release succeeded, using the real version from the Releases page. |
| `README.md` | Badge URLs, download button and release links. Update these when forking. |
| `LICENSE`, `NOTICE` | GPL-3.0 and third-party notices. Keep both when forking. |

### Tests

```sh
flutter analyze                                   # static checks
flutter test                                      # Dart unit and widget tests
cd android && ./gradlew :app:testDebugUnitTest    # Kotlin unit tests, after setup_android.sh
```

`flutter analyze` and `flutter test` run on every push and pull request through [CI](.github/workflows/ci.yml), together with a debug build and the Kotlin unit tests. The Kotlin tests cover pure logic the Dart tests cannot reach: file naming, temporary-file patterns and the foreground-service start decision. Behaviour that needs a real phone, such as the foreground service and MediaStore saving, has to be checked on a device.

### Documentation

[Start here](START_HERE.md) · [Contributing](CONTRIBUTING.md) · [Releasing](docs/RELEASING.md) · [Changelog](CHANGELOG.md) · [Help](docs/HELP.md) · [Privacy](docs/PRIVACY.md) · [Terms](docs/TERMS.md)

---

<a id="contributing"></a>
## Contributing

Bug reports and ideas are welcome: [open an issue](https://github.com/pabitra-senpai/Nexbyte/issues). For code changes, read [CONTRIBUTING.md](CONTRIBUTING.md) first. New sites need a handler in `lib/data/platforms/` and one line in `platform_registry.dart`; no UI work is required.

---

<a id="license"></a>
## License

Copyright (C) 2026 pabitra-senpai. Nexbyte is free software under the [GNU General Public License v3.0](LICENSE), or at your option any later version. You may use, study, change and share it as long as your changes are shared under the same license.

Third-party software (yt-dlp, youtubedl-android, FFmpeg, Flutter and the fonts) keeps its own license. See [NOTICE](NOTICE).

> Download only content you own or have permission to download, and respect each site's terms and your local copyright law. Nexbyte does not host or distribute content and does not circumvent DRM.

---

<div align="center">

<sub>Built with Flutter &amp; Kotlin · Powered by <a href="https://github.com/yt-dlp/yt-dlp">yt-dlp</a> · <a href="LICENSE">GPL-3.0</a></sub>

<sub><a href="#top">↑ Back to top</a></sub>

</div>
