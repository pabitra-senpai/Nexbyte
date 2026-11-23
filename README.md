<p align="center"><img src="docs/icon.png" width="120" alt="Nexbyte icon"></p>

# Nexbyte

**Paste a link. Get the file.**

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

Nexbyte is a free, open-source Android app that downloads **videos, audio, images and thumbnails**
from share links. Everything runs on your phone: no server, no account, no tracking.
Powered by [yt-dlp](https://github.com/yt-dlp/yt-dlp) through
[youtubedl-android](https://github.com/JunkFood02/youtubedl-android).

## Features
- Paste a link or use the Android **Share** sheet
- Video (choose quality), audio (M4A / MP3), images and thumbnails (multi-select for posts)
- Download queue, progress, pause / resume / cancel / retry, background downloads with notifications
- Saves to `Download/Nexbyte`, built-in library with search, share and delete
- Updates itself from GitHub Releases (verified with SHA-256)
- YouTube today; Instagram, Facebook and more are added one site at a time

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

## Build from source
Requirements: Flutter (stable), JDK 17, Android SDK.

    git clone https://github.com/pabitra-senpai/Nexbyte.git
    cd Nexbyte
    bash tools/setup_android.sh      # Windows: powershell -File tools\setup_android.ps1
    flutter pub get
    flutter run

Release signing and publishing are described in [docs/RELEASING.md](docs/RELEASING.md).

## Project layout
    lib/core/           theme, router, utils, config
    lib/data/platforms/ one file per website (add new sites here)
    lib/data/engine/    bridge to the native yt-dlp engine
    lib/features/       home, format, downloads, library, settings
    android_overlay/    native Android code (Kotlin), manifest, icons, Gradle
    tools/              setup scripts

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
