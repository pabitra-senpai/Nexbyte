<p align="center"><img src="docs/banner.png" alt="Nexbyte: Paste a link. Get the file." width="100%"></p>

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
- YouTube **playlists and channels**: pick the videos you want and download them together
- Optional **English and Bengali subtitles** saved inside the video file
- Built-in **browser** (Home > Browse): open any site, sign in on it and download from the page. Logins (Settings > Advanced > Logins) are used only for that site; a cookies.txt import is the backup way. For age-restricted or login-only links, from your own account
- Size estimate before you start, speed and time left while downloading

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

**Updates**
- Updates itself from GitHub Releases, verified with SHA-256
- "Later" on the update screen, and a switch to turn automatic checks off
- One tap updates the download engine (yt-dlp) when a site changes

## Limits

- Playlists and channels are cut at the **first 200 videos** to stay fast.
- Private, age-restricted or region-blocked videos cannot be downloaded, unless you turn on **login cookies** from your own account (see Help). Region blocks and DRM are never bypassed.
- Subtitles are available in English and Bengali where the site provides them.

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

New sites are added one at a time. See [Project layout](#project-layout) if you want to add one.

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

No location, contacts, SMS, call log or advertising ID access.

## Help

<details>
<summary>A download or a link stopped working?</summary>

Sites change often. Open **Settings → Download engine** and tap it to update yt-dlp, then try again.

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
<summary>Android says the app is blocked or unknown?</summary>

Nexbyte is installed from GitHub, not the Play Store. Allow **Install unknown apps** for the browser
or file manager you used, then open the APK again.

</details>

<details>
<summary>A video is private, age-restricted or blocked in my country?</summary>

Nexbyte cannot sign in for you. It will show a short message, and for some cases an
**Open in browser** button.

</details>

<details>
<summary>How do I use login cookies (optional)?</summary>

Only for links your own account can already watch (for example age-restricted videos).

1. In your desktop browser, log in to the site and export your cookies as a Netscape-format
   `cookies.txt` (a "cookies.txt" browser extension does this). Copy the file to your phone.
2. In Nexbyte open **Settings → Advanced → Import cookies.txt** and choose the file.
3. Retry the link. Turn **Use login cookies** off, or **Remove cookies**, at any time.

Notes: it is off by default; the file is stored privately on your phone, never uploaded or shared,
and is sent only to the site you download from. Use only your own account. It does not bypass DRM
or region blocks, and heavy downloading from one account may get that account limited by the site.
Cookies expire, so import a fresh file if links stop working.

</details>

## Privacy

- No account, no ads, no analytics, no tracking.
- Home can look at your clipboard for a supported link when the app opens. The text stays in memory only and is never stored or sent. Turn it off in **Settings → Clipboard suggestion**.
- Links are sent only to the site you are downloading from. The app also talks to GitHub to look for updates.
- Your history and settings stay on your phone. Clear history in **Settings** at any time.
- Android's cloud backup is off on purpose. **Settings → Backup & logs → Back up** saves a file only when you ask, and you decide where it goes (it never includes cookies).
- The **Error log** (Settings → Backup & logs) is kept on your phone only. Web links are hidden in it. Copy it and send it only if you want to report a problem; the app never sends it.
- If you import login cookies (optional), the file stays in app-private storage on your phone and you can remove it at any time.

## Build from source

Requirements: Flutter (stable), JDK 17, Android SDK.

```sh
git clone https://github.com/pabitra-senpai/Nexbyte.git
cd Nexbyte
bash tools/setup_android.sh      # Windows: powershell -File tools\setup_android.ps1
flutter pub get
flutter analyze
flutter test
flutter run
```

Release signing and publishing are described in [docs/RELEASING.md](docs/RELEASING.md).

## Project layout

```
lib/core/           theme, router, utils, config
lib/data/platforms/ one file per website (add new sites here)
lib/data/engine/    bridge to the native yt-dlp engine
lib/features/       home, format, downloads, library, settings
lib/shared/widgets/ shared UI pieces (cards, popups, buttons)
android_overlay/    native Android code (Kotlin), manifest, icons, Gradle
tools/              setup scripts
```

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
