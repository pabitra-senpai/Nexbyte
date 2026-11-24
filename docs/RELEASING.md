# Releasing Nexbyte

## How releases work now
Every push to `main` (except changes to `*.md`, `docs/` and `LICENSE`) runs the **Release**
workflow. It runs analyze + tests, builds one APK per CPU and publishes or refreshes the GitHub
Release for the version in `pubspec.yaml`. The tag `vX.Y.Z` is moved to the newest commit.
You can also start it by hand: Actions -> Release -> Run workflow.

To publish a **new version number**: edit `version:` in `pubspec.yaml` (e.g. `1.0.1+2`, the part
after `+` must always increase), update `CHANGELOG.md`, push. Installed apps then offer the update.

APK names are fixed (`nexbyte-arm64-v8a.apk`, ...), so the README button
`releases/latest/download/nexbyte-arm64-v8a.apk` always points to the newest build.

## Signing
- **Official releases:** add the 4 secrets below. Without `KEYSTORE_BASE64` the release job fails on
  purpose, so a build signed with the public dummy key can never be published as the latest release.
- **Test builds:** run the workflow by hand (Actions -> Release -> Run workflow) and tick `test_build`.
  It signs with the public dummy key in `tools/dummy-release.jks` and publishes a pre-release
  (tag `v<version>-test`) that is never marked latest and is ignored by the in-app updater.
  Phones that installed a dummy-signed build must uninstall it once before installing an official
  one, because Android refuses updates signed with a different key.

### Create the real key (one time)
Every release must be signed with the **same key**. If you lose it you can never update existing
installs. Back it up safely (not in the repo).

    keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias nexbyte

### GitHub secrets
Repository -> Settings -> Secrets and variables -> Actions -> New repository secret:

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

## Test the update flow
Install `v1.0.0`, publish `v1.0.1`, open the app: the update card should appear in Settings.
