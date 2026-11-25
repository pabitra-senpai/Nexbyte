# Changelog

All notable changes to Nexbyte are documented here, newest first.
Every entry below matches the published notes of the corresponding
[GitHub Release](https://github.com/pabitra-senpai/Nexbyte/releases) for that tag.

The changelog starts at v1.1.90. Releases before v1.1.90 are listed on the
[Releases](https://github.com/pabitra-senpai/Nexbyte/releases) page.

---

## [1.1.90](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.90) - 2026-11-25

- Improved: Wi-Fi only downloads continue as soon as Wi-Fi returns, and wait if the Wi-Fi has no internet
- Improved: Opening the same link again is much faster
- Improved: Error messages are more reliable and match the real problem
- Fixed: A resumed or retried download no longer shows its old progress or file link
- Improved: Leftover temporary files are cleaned up, and a download that stops responding now fails so you can retry
- New: "Auto-update engine" switch in Settings, and "Check engine version" shows the last result
- New: Light theme and a Theme setting (System default, Light or Dark)
- New: Choose any folder for your downloads and name files with a template like `{title}*{quality}*{date}`
- New: Pick subtitle languages for each video, set defaults in Settings, or download only the subtitles
- Improved: A file with the same name is never overwritten: it becomes "name (1)", "name (2)" ...
