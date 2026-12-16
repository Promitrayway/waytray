# Trayway — signed CI build

GitHub Actions builds the signed release **APK** and **AAB** for Google Play.
Release builds are never made on a local machine.

- Workflow: [`.github/workflows/android-release.yml`](../.github/workflows/android-release.yml)
- Runs on every push (any branch) and on demand (**Actions → Android Release
  Build → Run workflow**).
- Flutter is pinned to **3.50.3**, the version the game is tested with. Bump
  it on purpose, together with `android/` (match a fresh `flutter create`
  template for the new version).
- Artifacts: **`trayway-release-aab`** (upload this to Play Console) and
  **`trayway-release-apk`** (for side-loading on a test phone).

## 1. Create the upload keystore (once, ever)

Only if Trayway has no keystore yet. Play accepts updates only when they are
signed with the original upload key, so never make a second one.

Needs a JDK on PATH (`keytool -help` should work). From the project folder:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\generate_keystore.ps1
```

or on macOS/Linux/Git Bash:

```bash
bash scripts/generate_keystore.sh
```

The script asks only for company details (company, unit, city, state,
two-letter country code), a key alias and two passwords. It reads nothing
from your system: no username, machine name, IP address or location, and it
auto-fills nothing. It writes two gitignored files next to itself:

- `scripts/saucerline-upload.jks`: the keystore;
- `scripts/saucerline-keystore-base64.txt`: its base64 text for GitHub.

**Back up the `.jks` file and both passwords somewhere safe outside the
project folder.** If they are lost, Trayway can no longer be updated on Play
without Google's upload-key reset process.

## 2. Add the four GitHub Secrets

In the Trayway repository, set (run these yourself; type the values when
prompted):

```powershell
gh secret set SAUCERLINE_KEYSTORE_BASE64 -R <owner>/<repo> < scripts\saucerline-keystore-base64.txt
gh secret set SAUCERLINE_STORE_PASSWORD -R <owner>/<repo>
gh secret set SAUCERLINE_KEY_ALIAS -R <owner>/<repo>
gh secret set SAUCERLINE_KEY_PASSWORD -R <owner>/<repo>
```

## 3. What the workflow does

1. Checks out the code, sets up Java 17 and Flutter 3.50.3, runs
   `flutter pub get`.
2. Decodes the keystore from `SAUCERLINE_KEYSTORE_BASE64` into
   `android/app/saucerline-upload.jks` and writes `android/key.properties`
   from the other three secrets. Secrets travel only through environment
   variables and are never printed.
3. Builds `flutter build apk --release` and `flutter build appbundle
   --release`, both signed with the release key (`android/app/build.gradle.kts`
   uses the release signing config whenever `key.properties` exists).
4. Deletes the keystore and `key.properties` in an `if: always()` step.
5. Uploads the two artifacts.

## 4. Before the first Play upload

- Bump `version:` in `pubspec.yaml` (`1.0.0+1` → the `+N` is the versionCode)
  above any build already uploaded.
- In Play Console, accept **Play App Signing**: Google keeps the app signing
  key, and the keystore above is the **upload key**.
