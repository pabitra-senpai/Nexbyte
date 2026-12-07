# Security policy

## Supported versions

Only the newest GitHub Release receives security fixes. Older releases are
kept for history but are not patched — please update to the latest release.

| Version | Supported |
| --- | --- |
| Latest release | Yes |
| Older releases | No |

## Reporting a vulnerability

Please **do not** open a public issue for a security problem.

Report it privately through GitHub's private vulnerability reporting:

<https://github.com/pabitra-senpai/Nexbyte/security/advisories/new>

Please include as much of this as you can:

- Nexbyte version and yt-dlp (engine) version
- Android version and phone model
- Steps to reproduce, and the impact you observed
- Relevant error-log lines, if any

Please **do not** include account cookies, passwords, private or login-only
links, or anything else you would not want shared. Describe the site and link
type instead.

This is a solo project maintained in spare time, so there is no guaranteed
response time — but reports are read, and an acknowledgement within about a
week is the aim. Confirmed problems will be fixed in a new release, and the
advisory will be published once a fix is available.

## Notes on this app's security model

- Release APKs are signed with the official key and published with
  `SHA256SUMS.txt`. The in-app updater verifies the SHA-256 of the downloaded
  APK before offering to install it — if a checksum ever differs, do not
  install that build and report it privately.
- Nexbyte collects no analytics and has no account system; downloading needs
  no sign-in (see [docs/PRIVACY.md](docs/PRIVACY.md)).
- Problems in yt-dlp, youtubedl-android, or FFmpeg themselves are best
  reported to those upstream projects; a problem in how Nexbyte *uses* them
  belongs here.
