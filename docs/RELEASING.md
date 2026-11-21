# Releasing Nexbyte

## One-time: signing key
Every release must be signed with the **same key**, otherwise Android refuses to update the app.
If you lose this key you can never update existing installs. Back it up safely (not in the repo).

    keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias nexbyte

## One-time: GitHub secrets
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

## Every release
1. Edit `version:` in `pubspec.yaml` (e.g. `1.0.1+2`, the part after `+` is the build number and must always increase).
2. Update `CHANGELOG.md`.
3. Commit and push.
4. Tag and push the tag (the tag must equal the version, with a leading `v`):

       git tag v1.0.1
       git push origin v1.0.1

5. Open the repository's Actions tab. When the "Release" workflow finishes, the new release appears under Releases with per-CPU APKs and `SHA256SUMS.txt`.
6. Installed apps will offer the update (Settings -> Check for app update, or automatically on launch).

## Before the first release
- Set `repoOwner` in `lib/core/app_config.dart` to your GitHub username.
- Make sure `android/` is committed (run `tools/setup_android.sh` first).
- Test locally: `flutter build apk --release --split-per-abi`.

## Test the update flow
Install `v1.0.0`, publish `v1.0.1`, open the app: the update card should appear in Settings.
