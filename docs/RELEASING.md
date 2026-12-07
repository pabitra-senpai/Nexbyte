# Releasing Nexbyte

## How releases work

Every push to `main` runs the **Release** workflow, except pushes that only change `*.md`,
`docs/` or `LICENSE`. The workflow runs analyze and tests, builds one APK per CPU and publishes
a GitHub Release. You can also start it by hand: Actions → Release → Run workflow.

The version is computed, not typed by hand. The workflow takes `MAJOR.MINOR` from `version:` in
`pubspec.yaml` (currently `1.1`) and appends the GitHub Actions run number, so run 91 publishes
`v1.1.91`. A normal release needs **no manual version bump**. Change `MAJOR.MINOR` only to start a
new series such as `1.2.x`. The full `version:` in `pubspec.yaml` (`1.1.0`) is used only by local and
CI debug builds; release builds override it with `--build-name` and `--build-number`.

Run numbers also count manual and failed runs, so published versions can skip values. This is normal.
Because of this, **the next version number is not known until the workflow has finished**.

Older releases and tags are kept. Only the newest one is marked `Latest`; test builds are
pre-releases and never `Latest`. To remove old releases, do it by hand on GitHub and delete the
matching tags.

## The two release notes files

| File | When to edit | Why |
|---|---|---|
| `whatsnew.txt` | **Before** you push code | The workflow copies it into the GitHub Release and the in-app update screen. Max 10 lines, each starting with `- `. |
| `CHANGELOG.md` | **After** the release succeeded | The heading needs the real version number, which only exists once the run has finished. |

### Rule: never guess the version in CHANGELOG.md

A run can fail (analyze, tests, signing, network), and then that version is never published. If
`CHANGELOG.md` already lists a guessed number, it is wrong. So:

1. Change the code and write the notes in `whatsnew.txt`.
2. Push to `main`.
3. Open Actions → Release and wait until the run is **green**.
4. Open the [Releases](https://github.com/pabitra-senpai/Nexbyte/releases/latest) page and read the
   real version, for example `v1.1.165`.
5. Only now add a section at the top of `CHANGELOG.md` with that exact version and the same notes
   as `whatsnew.txt`, then push. This push changes only `*.md`, so it does **not** start a new release.
6. In that same push, clear the used notes out of `whatsnew.txt` (keep only the `#` comment lines).
   Old notes left in the file are reused by the next release. A push touching only `whatsnew.txt`
   does not start a release either (it is in `paths-ignore`), so clearing is always safe.

If the run failed, fix the problem and push again. The next successful run gives the next version.
Do not add anything to `CHANGELOG.md` for the failed run.

CHANGELOG section format:

    ## [1.1.165](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.165) - 2026-12-02

    - Improved: short, plain description of the change

    ---

APK names are fixed (`nexbyte-arm64-v8a.apk`, ...), so the README button
`releases/latest/download/nexbyte-arm64-v8a.apk` always points to the newest build.

## Signing

- **Official releases:** add the 4 secrets below. Without `KEYSTORE_BASE64` the release job fails on
  purpose, so a build signed with the public dummy key can never become the latest release.
- **Test builds:** run the workflow by hand (Actions → Release → Run workflow) and tick `test_build`.
  It signs with the public dummy key in `tools/dummy-release.jks` and publishes a pre-release
  (tag `v<version>-test`) that is never marked latest and is ignored by the in-app updater.
  Phones that installed a dummy-signed build must uninstall it once before installing an official
  one, because Android refuses updates signed with a different key.

### Create the real key (one time)

Every release must be signed with the **same key**. If you lose it you can never update existing
installs. Back it up safely, and never put it in the repository.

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

1. Write the notes in `whatsnew.txt`.
2. Push the code to `main`.
3. Wait for Actions → Release to finish **green**. If it failed, fix and push again; do not touch `CHANGELOG.md`.
4. On the [Releases](https://github.com/pabitra-senpai/Nexbyte/releases/latest) page, confirm `Latest`,
   the three APKs and `SHA256SUMS.txt`, and note the real version.
5. Add that version's section to the top of `CHANGELOG.md`, clear the used notes from `whatsnew.txt`, and push (no new release starts).
6. Open the app, check for the update card, install it and verify the version in Settings.

## Test the update flow

Install the current release, push a code change (the next run number becomes the new version),
then open the app: the update card should appear in Settings. Compare the APK's SHA-256 with
`SHA256SUMS.txt` before installing.
