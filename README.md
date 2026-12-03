<p align="center">
  <img src="docs/icon.png" alt="Nexbyte app icon" width="72" height="72">
</p>

<h1 align="center">Nexbyte</h1>

<p align="center"><b>Paste a link. Get the file.</b></p>

<p align="center">
  <a href="https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-arm64-v8a.apk">
    <img src="https://img.shields.io/badge/Download-APK-FB2640?style=for-the-badge&logo=android&logoColor=white" alt="Download APK" height="48">
  </a>
</p>

<p align="center">
  <a href="https://github.com/pabitra-senpai/Nexbyte/releases/latest"><img src="https://img.shields.io/github/v/release/pabitra-senpai/Nexbyte?style=flat-square&color=FB2640&label=latest" alt="Latest release"></a>
  <a href="https://github.com/pabitra-senpai/Nexbyte/releases"><img src="https://img.shields.io/github/downloads/pabitra-senpai/Nexbyte/total?style=flat-square&color=FB2640&label=downloads" alt="Downloads"></a>
  <a href="https://github.com/pabitra-senpai/Nexbyte/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/pabitra-senpai/Nexbyte/ci.yml?style=flat-square&label=build" alt="Build"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-FB2640?style=flat-square" alt="License"></a>
  <img src="https://img.shields.io/badge/Android-7.0%2B-FB2640?style=flat-square&logo=android&logoColor=white" alt="Android 7.0+">
</p>

Nexbyte is a free, open-source Android app that saves **videos, audio, images and thumbnails**
from share links. Everything runs on your phone: **no server, no account, no ads, no tracking.**

Powered by [yt-dlp](https://github.com/yt-dlp/yt-dlp) through
[youtubedl-android](https://github.com/JunkFood02/youtubedl-android).

<!--
  Screenshots: add 3 phone screenshots to docs/ (for example docs/home.png,
  docs/format.png, docs/downloads.png) and replace this comment with:

  <p align="center">
    <img src="docs/home.png" width="31%" alt="Home">
    <img src="docs/format.png" width="31%" alt="Choosing a format">
    <img src="docs/downloads.png" width="31%" alt="Downloads">
  </p>
-->

## Contents

- [How it works](#how-it-works)
- [Features](#features)
- [Limits](#limits)
- [Supported sites](#supported-sites)
- [Download](#download)
- [Changelog](#changelog)
- [Permissions](#permissions)
- [Help](#help)
- [Privacy](#privacy)
- [Build from source](#build-from-source)
- [Tests](#tests)
- [Project layout](#project-layout)
- [Contributing](#contributing)
- [Legal](#legal)
- [License](#license)

## How it works

1. **Copy** a link, or tap **Share** in another app and choose Nexbyte.
2. **Choose** Video, Audio or Image, then the quality. File sizes are shown before you download.
3. **Download.** It keeps going in the background, and the file lands in `Download/Nexbyte`.

## Features

**Downloading**
- Video (pick the quality), audio (M4A or MP3), images and thumbnails
- YouTube **playlists and channels**: pick the videos you want and download them together,
  each in its own quality if you like
- Optional **subtitles** saved inside the video file, or on their own as `.srt`. Choose from 18 languages
  (English, Bengali, Hindi, Urdu, Arabic, Spanish and more); the same switch works for a whole playlist
- Size estimate before you start, speed and time left while downloading
- **Asks before it costs you**: a confirmation when a big download would use mobile data
  (a playlist of 20 or more videos always asks) or when your phone is nearly full

**Queue and library**
- Pause, resume, cancel (with Undo) and retry, or retry all failed at once
- Downloads continue in the background with a notification, even after you leave the app
- Built-in library with search, filters, sorting, open, share and delete
- Videos and audio play in a built-in player (skip 10 seconds, seek bar, screen stays on)
- Tap a running download to see a large preview with live progress, speed and time left
- Home offers a link you just copied with one tap (can be turned off in Settings)
- Works on tablets and in landscape, with screen reader labels and large-font support
- Select several files to share or delete together; files deleted outside the app are marked "File missing"
- Settings for default quality, number of simultaneous downloads and Wi-Fi only
- A download that stops because the connection dropped is retried by itself (up to 3 times, waiting longer each time; can be turned off in Settings)
- **Back up** and **Restore** your settings and Library list as a file you keep yourself (Settings > Backup & logs)
- Library and download queue are kept in a small database on your phone, so long lists open and save quickly.
  Updating from an older version moves your existing list over by itself, and the old copy is kept

**Updates**
- Updates itself from GitHub Releases, verified with SHA-256
- "Later" on the update screen, and a switch to turn automatic checks off
- One tap updates the download engine (yt-dlp) when a site changes

## Limits

- Playlists and channels are cut at the **first 200 videos** to stay fast.
- Private, age-restricted, login-only or region-blocked videos cannot be downloaded. Nexbyte does not sign in to any site, and region blocks and DRM are never bypassed.
- Subtitles are saved only where the site provides them, in the languages you choose
  (Settings > Subtitle languages). For a playlist, those Settings languages are used for every video.
- File sizes of a whole playlist are not known in advance, so for playlists the phone-space check uses a rough
  estimate and the mobile-data question is based on the number of videos.

## Supported sites

| Site | Status |
|---|---|
| YouTube (videos, Shorts, playlists, channels) | Supported |
| Instagram (reels, videos, photos, carousels - public posts) | Supported |
| Facebook (videos, Reels, Watch, fb.watch links - public videos) | Supported |
| Pinterest (video pins, image pins, pin.it links - public pins) | Supported |
| Vimeo (videos, unlisted links, showcases and channels - public videos) | Supported |
| Dailymotion (videos, dai.ly links, playlists) | Supported |
| SoundCloud (tracks, sets, on.soundcloud.com links - audio only, public tracks) | Supported |
| TikTok (videos, vm.tiktok.com short links, a person's videos - public videos) | Supported |
| Reddit (video posts, share links, redd.it links - public posts) | Supported |
| Twitch (past broadcasts, clips, collections - live streams not yet) | Supported |
| Bilibili (videos, b23.tv links, series parts, lists - lower qualities without a login) | Supported |
| X (Twitter) (videos and GIFs, t.co links - public posts) | Supported |
| Threads (public video posts) | Supported |
| Snapchat (Spotlight, public stories, snapchat.com/t links) | Supported |
| LinkedIn (public video posts, lnkd.in links) | Supported |
| Any other site that yt-dlp supports | Best effort |

The sites above have their own handling. Any other `http`/`https` link is passed to yt-dlp as it is:
if yt-dlp knows the site, the file downloads; if not, Nexbyte shows yt-dlp's own error. Some sites need a
login or are limited to certain regions, and Nexbyte cannot get around that. See
[Project layout](#project-layout) if you want to add site-specific handling.

## Download

| Your phone | Download |
|---|---|
| Most phones (64-bit, 2017 and newer) | [**nexbyte-arm64-v8a.apk**](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-arm64-v8a.apk) |
| Older 32-bit phones | [nexbyte-armeabi-v7a.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-armeabi-v7a.apk) |
| Emulator / x86 | [nexbyte-x86_64.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-x86_64.apk) |

All files and checksums are on the [Releases](https://github.com/pabitra-senpai/Nexbyte/releases/latest) page.
Not sure which one? Pick `arm64-v8a`.

**Install in 3 steps**
1. Tap the download button above on your phone.
2. Open the downloaded APK. If Android asks, allow **Install unknown apps** for your browser.
3. Tap **Install**, then open Nexbyte.

> **Upgrading from an early test build?** Those builds used a temporary signing key.
> Uninstall the old version once before installing the current release — otherwise
> Android will refuse to install the update. Releases from the official key install
> over each other normally.

**Verify your download**

```sh
sha256sum nexbyte-arm64-v8a.apk
```

Compare the output with `SHA256SUMS.txt` on the [Releases](https://github.com/pabitra-senpai/Nexbyte/releases/latest)
page. The in-app updater performs this check automatically.

**Follow releases**
- The app updates itself from GitHub Releases; automatic checks can be turned off in Settings.
- To get updates outside the app, add the repo to [Obtainium](https://github.com/ImranR98/Obtainium).

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for the changes in the current release.

## Permissions

- **Internet** — read the link and fetch the file from the site you chose
- **Storage** — save files to `Download/Nexbyte`
- **Notifications** — show progress for downloads running in the background
- **Foreground service (data sync)** — keeps a download alive while the screen is off or the app is closed

No location, contacts, SMS, call log or advertising ID access.

## Help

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

Some phone makers stop background apps to save battery. Allow notifications for Nexbyte and set its
battery use to **Unrestricted** (or "No restrictions") in Android's app settings. Paused or interrupted
downloads can be resumed from the **Downloads** tab.

</details>

<details>
<summary>The file name has "(1)" at the end?</summary>

Nexbyte never overwrites a file. If a file with the same name is already in `Download/Nexbyte`, the new one
is saved as `name (1).ext`, then `name (2).ext`, and so on.

</details>

<details>
<summary>Android says the app is blocked or unknown?</summary>

Nexbyte is installed from GitHub, not the Play Store. Allow **Install unknown apps** for the browser
or file manager you used, then open the APK again.

</details>

<details>
<summary>A video is private, age-restricted or blocked in my country?</summary>

Nexbyte cannot sign in for you. It will show a short message explaining why the link cannot be downloaded.

</details>

## Privacy

- No account, no ads, no analytics, no tracking.
- Home can look at your clipboard for a supported link when the app opens. The text stays in memory only and is never stored or sent. Turn it off in **Settings → Clipboard suggestion**.
- Links are sent only to the site you are downloading from. The app also talks to GitHub to look for updates and to load the pages under **Settings → About**. The full text is in [docs/PRIVACY.md](docs/PRIVACY.md).
- Your history, download queue and settings stay on your phone (settings in Android's app preferences, Library and
  queue in a local database). Clear history in **Settings** at any time.
- Android's cloud backup is off on purpose. **Settings → Backup & logs → Back up** saves a file only when you ask, and you decide where it goes.
- The **Error log** (Settings → Backup & logs) is kept on your phone only. Web links are hidden in it. Copy it and send it only if you want to report a problem; the app never sends it.

## Build from source

Requirements: Flutter (stable), JDK 17, Android SDK. Run `flutter doctor` to check them.

```sh
git clone https://github.com/pabitra-senpai/Nexbyte.git
cd Nexbyte
bash tools/setup_android.sh      # Windows: powershell -File tools\setup_android.ps1
flutter pub get
flutter analyze
flutter test
flutter run                      # a real phone, or an emulator with Google APIs
```

`setup_android.sh` creates the `android/` folder with `flutter create` and copies `android_overlay/`
(the Kotlin engine bridge, manifest, icons and Gradle files) into it. The folder is not committed, so
**native changes always go in `android_overlay/`**. If the build fails, see
[START_HERE.md](START_HERE.md#5-if-something-does-not-compile).

Release signing and publishing are described in [docs/RELEASING.md](docs/RELEASING.md).

## Tests

```sh
flutter analyze                                   # static checks
flutter test                                      # Dart unit and widget tests (test/)
cd android && ./gradlew :app:testDebugUnitTest    # Kotlin unit tests (after setup_android.sh)
```

- `flutter analyze` and `flutter test` run on every push and pull request (see `.github/workflows/ci.yml`),
  together with a debug build and the Kotlin unit tests.
- The Kotlin tests cover the pure logic that Flutter tests cannot reach (file naming, temp file names,
  the foreground-service start decision). Behaviour that needs a real phone, such as the foreground service or
  saving into MediaStore, has to be checked on a device.
- Every push to `main` also publishes a release; see [docs/RELEASING.md](docs/RELEASING.md).

## Project layout

```
lib/core/                 theme, router, utils, config, error log, backup
lib/data/platforms/       one file per website (add new sites here)
lib/data/engine/          bridge to the native yt-dlp engine
lib/data/models/          media, download and library models
lib/data/repositories/    settings, updates, and record_store.dart (Library + queue storage, SQLite)
lib/features/             home, format, downloads, library, player, settings, onboarding
lib/shared/widgets/       shared UI pieces (cards, popups, buttons)
android_overlay/          native Android code (Kotlin), manifest, icons, Gradle, Kotlin unit tests
test/                     Dart tests; integration_test/ has a smoke test
tools/                    setup scripts
docs/                     release guide and app icon
```

**How it fits together:** the Dart side (Riverpod for state, go_router for screens) asks the native side
over a method channel (`nexbyte/engine`) to run yt-dlp. Progress comes back through event channels, a
foreground service keeps downloads alive, and finished files are saved to `Download/Nexbyte` (or a folder
you pick) with MediaStore.

To add site-specific handling: create `<site>_handler.dart` in `lib/data/platforms/`, add it to
`platform_registry.dart` (before the generic fallback, which stays last) and set `enabled => true`.
No UI changes are needed. Sites without a handler already work through `generic_handler.dart`.

## Contributing

Bug reports and ideas are welcome: please [open an issue](https://github.com/pabitra-senpai/Nexbyte/issues).
Code changes are described in [CONTRIBUTING.md](CONTRIBUTING.md).

## Legal

Download only content you own or have permission to download, and respect each site's terms
and your local copyright law. Nexbyte does not host or distribute content and does not
circumvent DRM.

## License

Copyright (C) 2026 pabitra-senpai. Nexbyte is free software under the
[GNU General Public License v3.0](LICENSE) (or, at your option, any later version).
You may use, study, change and share it, as long as your changes are shared under the same license.

Third-party software (yt-dlp, youtubedl-android, FFmpeg, Flutter, fonts) keeps its own license.
See [NOTICE](NOTICE) for the list.
