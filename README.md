<p align="center"><img src="docs/icon.png" width="120" alt="Nexbyte icon"></p>

# Nexbyte

Paste a link. Get the file.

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

## Install
Download the APK for your phone from the [Releases](../../releases) page
(most phones: `arm64-v8a`). Allow "Install unknown apps" when asked.
You can also follow releases with [Obtainium](https://github.com/ImranR98/Obtainium).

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
GPL-3.0 (see LICENSE).
