# LotteryMigo app — Codemagic guide (for Nabin)

Short version: sign in, add the repo, set up signing, run Android first.

## Before you start
- GitHub repo is live: https://github.com/lotterymigo/lotterymigo-app (branch `main`)
- Bundle ID (both platforms): `com.lotterymigo.lotterymigo`
- Do NOT publish to any store from Codemagic yet — first runs are test builds only.
- One thing still missing on GitHub: the 36 app-icon files (see "Icons" below).
  The builds will fail without them, so do that upload first.

## 0. Upload the missing icons (do this first)
The GitHub push carried text files only, so the 36 icon files are not in the
repo yet. They are Flutter's default icons for now — they unblock the build,
and a real LotteryMigo logo should replace them before store submission.
- File with all 36, paths preserved: `missing-icons.zip` in the project folder
  (ask Muse for the link if you don't have it).
- Easiest way: on github.com, open the repo, go into each folder below and
  use **Add file → Upload files**, dragging the matching files from the zip:
  - `android/app/src/main/res/mipmap-hdpi/` … `mipmap-xxxhdpi/` — 5 files
    (`ic_launcher.png` in each)
  - `ios/Runner/Assets.xcassets/AppIcon.appiconset/` — 15 files
  - `ios/Runner/Assets.xcassets/LaunchImage.imageset/` — 3 files
  - `macos/Runner/Assets.xcassets/AppIcon.appiconset/` — 7 files
  - `web/icons/` + `web/favicon.png` — 5 files
  - `windows/runner/resources/app_icon.ico` — 1 file
- Alternative: a plain `git push` from any computer with git access uploads
  them all at once (they are already committed locally).

## 1. Sign in to Codemagic
1. Go to https://codemagic.io and tap **Sign in with GitHub**.
2. Sign in as the **lotterymigo** GitHub account.
3. Tap **Add application** (or Applications → Add), pick
   **lotterymigo/lotterymigo-app**, and confirm. Codemagic will find
   `codemagic.yaml` in the repo automatically.

## 2. iOS signing (needed before the iOS workflow can run)
You need an active Apple Developer Program membership ($99/year).
1. In App Store Connect (appstoreconnect.apple.com), go to
   **Users and Access → Integrations → App Store Connect API** and create a
   key with App Manager access. Save the Issuer ID, Key ID, and the .p8 file
   — Apple shows the .p8 download only once.
2. In Codemagic, go to **Team settings → Integrations → Developer Portal**
   and add that API key.
3. That's it — the workflow's `ios_signing` block (app_store,
   `com.lotterymigo.lotterymigo`) makes Codemagic fetch the certificate and
   provisioning profile, and `xcode-project use-profiles` writes the export
   options the build needs. Never type your Apple ID password into Codemagic.

## 3. Android signing (needed before the .aab can go to the Play Store)
1. In Codemagic, open the app → workflow settings → **Android code signing**.
2. Either upload your existing keystore or let Codemagic generate one.
   Keep the keystore file and its passwords safe — losing them means you
   can never update the app under the same Play Store listing.
3. The Play Console $25 one-time fee is paid separately in the Play Console,
   not in Codemagic.
4. Note: the .apk test build works even before signing is set up (Flutter
   falls back to debug signing for the APK). The .aab needs real signing.

## 4. Run the builds — Android first
1. In Codemagic, open the app and start the **Android** workflow first.
   It needs no Apple signing.
2. When it succeeds, download the `.apk` from Build artifacts and install
   it on your Android phone to test the app.
3. Then start the **iOS** workflow (needs step 2 done). It produces an
   `.ipa` for TestFlight.
4. If a build fails, tap into the failed step and read the red error lines —
   send them to Muse and say which workflow failed.

## What each workflow does
- **android-workflow**: `flutter analyze` → `flutter pub get` →
  `flutter build appbundle --release` (.aab for Play Store) →
  `flutter build apk --release` (.apk for a quick phone test).
- **ios-workflow**: `flutter analyze` → `flutter pub get` →
  `xcode-project use-profiles` → `flutter build ipa --release` (.ipa).

## Files in the repo
- `codemagic.yaml` — both workflows (fixed Dec 7: iOS signing block added,
  APK step added).
- `missing-icons.zip` — the 36 icon files to upload to GitHub (helper file,
  not part of the app).
- `PUSH-STATUS.md` — full status log.
