<p align="center"><img src="docs/icon.png" width="120" alt="Nexbyte icon"></p>

<h1 align="center">Nexbyte</h1>

<p align="center"><b>Paste a link. Get the file.</b></p>

<p align="center">
  <a href="https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-arm64-v8a.apk">
    <img src="https://img.shields.io/badge/Download-APK-C6FF3D?style=for-the-badge&logo=android&logoColor=black" alt="Download APK" height="48">
  </a>
</p>

<p align="center">
  <a href="https://github.com/pabitra-senpai/Nexbyte/releases/latest"><img src="https://img.shields.io/github/v/release/pabitra-senpai/Nexbyte?style=flat-square&color=C6FF3D&label=latest" alt="Latest release"></a>
  <a href="https://github.com/pabitra-senpai/Nexbyte/releases"><img src="https://img.shields.io/github/downloads/pabitra-senpai/Nexbyte/total?style=flat-square&color=C6FF3D&label=downloads" alt="Downloads"></a>
  <a href="https://github.com/pabitra-senpai/Nexbyte/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/pabitra-senpai/Nexbyte/ci.yml?style=flat-square&label=build" alt="Build"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License"></a>
  <img src="https://img.shields.io/badge/Android-7.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Android 7.0+">
</p>

Nexbyte is a free, open-source Android app that saves **videos, audio, images and thumbnails**
from share links. Everything runs on your phone: **no server, no account, no ads, no tracking.**

Powered by [yt-dlp](https://github.com/yt-dlp/yt-dlp) through
[youtubedl-android](https://github.com/JunkFood02/youtubedl-android).

<!--
  Screenshots: add 3-4 phone screenshots to docs/ (for example docs/home.png, docs/format.png,
  docs/downloads.png) and show them here, one row:
  <p align="center"><img src="docs/home.png" width="22%"> <img src="docs/format.png" width="22%"> ...</p>
-->

## How it works
1. **Copy** a link, or tap **Share** in another app and choose Nexbyte.
2. **Choose** Video, Audio or Image, then the quality. File sizes are shown before you download.
3. **Download.** It keeps going in the background, and the file lands in `Download/Nexbyte`.

## Features

**Downloading**
- Video (pick the quality), audio (M4A or MP3), images and thumbnails
- YouTube **playlists and channels**: pick the videos you want and download them together (first 200 videos of a list)
- Optional **English and Bengali subtitles** saved inside the video file
- Size estimate before you start, speed and time left while downloading

**Queue and library**
- Pause, resume, cancel (with Undo) and retry, or retry all failed at once
- Downloads continue in the background with a notification, even after you leave the app
- Built-in library with search, filters, open, share and delete
- Settings for default quality, number of simultaneous downloads and Wi-Fi only

**Updates**
- Updates itself from GitHub Releases, verified with SHA-256
- "Later" on the update screen, and a switch to turn automatic checks off
- One tap updates the download engine (yt-dlp) when a site changes

## Supported sites

| Site | Status |
|---|---|
| YouTube (videos, Shorts, playlists, channels) | Supported |
| Instagram (reels, videos, photos, carousels - public posts) | Supported |
| Facebook | Coming soon |
| TikTok, X (Twitter), Reddit, Pinterest, Vimeo, Dailymotion, Twitch, SoundCloud, Threads, Snapchat, LinkedIn, Bilibili | Coming soon |

New sites are added one at a time. See [Project layout](#project-layout) if you want to add one.

## Download

| Your phone | Download |
|---|---|
| Most phones (64-bit, 2017 and newer) | [**nexbyte-arm64-v8a.apk**](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-arm64-v8a.apk) |
| Older 32-bit phones | [nexbyte-armeabi-v7a.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-armeabi-v7a.apk) |
| Emulator / x86 | [nexbyte-x86_64.apk](https://github.com/pabitra-senpai/Nexbyte/releases/latest/download/nexbyte-x86_64.apk) |

All files and checksums are on the [Releases](https://github.com/pabitra-senpai/Nexbyte/releases/latest) page.

**Install in 3 steps**
1. Tap the download button above on your phone.
2. Open the downloaded APK. If Android asks, allow **Install unknown apps** for your browser.
3. Tap **Install**, then open Nexbyte.

Not sure which one? Pick `arm64-v8a`. You can also follow releases with
[Obtainium](https://github.com/ImranR98/Obtainium). After the first install the app updates itself.

## Help

**A download or a link stopped working.**
Sites change often. Open **Settings → Download engine** and tap it to update yt-dlp, then try again.

**"Taking too long" on a link.**
Check your connection and tap **Retry**. Very large playlists and channels are cut at 200 videos to stay fast.

**Where are my files?**
In `Download/Nexbyte` on your phone, and in the **Library** tab of the app.

**Android says the app is blocked or unknown.**
Nexbyte is installed from GitHub, not the Play Store. Allow **Install unknown apps** for the browser
or file manager you used, then open the APK again.

**A video is private, age-restricted or blocked in my country.**
Nexbyte cannot sign in for you. It will show a short message, and for some cases an
**Open in browser** button.

## Privacy
- No account, no ads, no analytics, no tracking.
- Links are sent only to the site you are downloading from. The app also talks to GitHub to look for updates.
- Your history and settings stay on your phone. Clear history in **Settings** at any time.

## Build from source
Requirements: Flutter (stable), JDK 17, Android SDK.

    git clone https://github.com/pabitra-senpai/Nexbyte.git
    cd Nexbyte
    bash tools/setup_android.sh      # Windows: powershell -File tools\setup_android.ps1
    flutter pub get
    flutter analyze
    flutter test
    flutter run

Release signing and publishing are described in [docs/RELEASING.md](docs/RELEASING.md).

## Project layout
    lib/core/           theme, router, utils, config
    lib/data/platforms/ one file per website (add new sites here)
    lib/data/engine/    bridge to the native yt-dlp engine
    lib/features/       home, format, downloads, library, settings
    lib/shared/widgets/ shared UI pieces (cards, popups, buttons)
    android_overlay/    native Android code (Kotlin), manifest, icons, Gradle
    tools/              setup scripts

To add a website: create `<site>_handler.dart` in `lib/data/platforms/`, add it to
`platform_registry.dart` and set `enabled => true`. No UI changes are needed.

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
