# Releasing Nexbyte

## How releases work now

Every push to `main` (except changes to `*.md`, `docs/` and `LICENSE`) runs the **Release**
workflow. It runs analyze + tests, builds one APK per CPU and publishes a GitHub Release.
You can also start it by hand: Actions → Release → Run workflow.

The version is computed, not typed by hand: the workflow takes `MAJOR.MINOR` from
`version:` in `pubspec.yaml` (currently `1.1`) and appends the GitHub Actions run number,
so run 91 publishes `v1.1.91`, run 92 publishes `v1.1.92`, and so on. A normal release
therefore needs **no manual version bump**. Change `MAJOR.MINOR` in `pubspec.yaml` only
when you want a new series such as `1.2.x`. The full version in `pubspec.yaml` (`1.1.0`) is
only used by local and CI debug builds; release builds override it with `--build-name` and
`--build-number`.

Older releases and tags are **kept**: nothing in the workflow deletes them, so the
[Releases](https://github.com/pabitra-senpai/Nexbyte/releases) page lists every published build
and the list grows with each push. Only the newest one is marked `Latest` (test builds are
pre-releases and never `Latest`). Run numbers also count manual and failed runs, so the
published version numbers can skip values; this is normal. If you ever want to remove old
releases, do it by hand on GitHub (and delete the matching tags).

To publish a release:

1. Add a new section at the top of [CHANGELOG.md](../CHANGELOG.md) for the upcoming version.
2. Put the same notes in `whatsnew.txt` (max 10 lines starting with `- `).
3. Push code to `main`. Installed apps then offer the update.

APK names are fixed (`nexbyte-arm64-v8a.apk`, ...), so the README button
`releases/latest/download/nexbyte-arm64-v8a.apk` always points to the newest build.

## Signing

- **Official releases:** add the 4 secrets below. Without `KEYSTORE_BASE64` the release job fails on
  purpose, so a build signed with the public dummy key can never be published as the latest release.
- **Test builds:** run the workflow by hand (Actions → Release → Run workflow) and tick `test_build`.
  It signs with the public dummy key in `tools/dummy-release.jks` and publishes a pre-release
  (tag `v<version>-test`) that is never marked latest and is ignored by the in-app updater.
  Phones that installed a dummy-signed build must uninstall it once before installing an official
  one, because Android refuses updates signed with a different key.

### Create the real key (one time)

Every release must be signed with the **same key**. If you lose it you can never update existing
installs. Back it up safely (not in the repo).

    keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias nexbyte

### GitHub secrets

Repository → Settings → Secrets and variables → Actions → New repository secret:

| Secret | Value |
|---|---|
| `KEYSTORE_BASE64` | the keystore file encoded as base64 (see below) |
| `KEYSTORE_PASSWORD` | the store password you chose |
| `KEY_PASSWORD` | the key password you chose |
| `KEY_ALIAS` | `nexbyte` |

Base64 encode:

- Linux: `base64 -w0 upload-keystore.jks`
- macOS: `base64 -i upload-keystore.jks | pbcopy`
- Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard`

## Release checklist

1. Update `CHANGELOG.md` (new section at the top) and `whatsnew.txt`.
2. Push code to `main`. The workflow picks the next version from the run number.
3. Check the workflow finished successfully in Actions → Release.
4. On the [Releases](https://github.com/pabitra-senpai/Nexbyte/releases/latest) page, confirm
   `Latest`, the three APKs and `SHA256SUMS.txt` are all present.
5. Open the app and check for the update card, then install and verify the version in Settings.

## Test the update flow

Install the current release, push a code change (the next run number becomes the new version),
then open the app: the update card should appear in Settings. Compare the APK's SHA-256 with
`SHA256SUMS.txt` before installing.
