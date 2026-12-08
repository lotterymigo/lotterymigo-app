# LotteryMigo app — GitHub + Codemagic status

Last updated: 2026-12-07 (evening, MST). Account: `lotterymigo` (GitHub account_id `429379d3b7f14669b406c91d225b8d75`, default).

## Local project — READY

- Source: `~/workspace/lotterymigo-app/` (Flutter, 6 tabs, bundle id `com.lotterymigo.lotterymigo`, version 1.0.0+1)
- Local git repo initialised, branch `main`, initial commit `9ed6337` — "LotteryMigo Flutter app — initial scaffold (6 tabs, offline sample data, ads off)"
- 143 files committed. Excluded by .gitignore: `build/`, `.dart_tool/`, `.idea/`, `android/.gradle/`, `ios/Flutter/ephemeral/`, `android/local.properties` (no secrets in git).
- `flutter analyze` clean, tests pass, web build works (verified at scaffold time).

## GitHub — BLOCKED (known 403, do not blind-retry)

- Target repo: `lotterymigo/lotterymigo-app` — **does not exist yet** (verified 404 via GitHub connector, 2026-12-07).
- Attempted `create_repository` via the GitHub connector (approved): failed with
  `POST https://api.github.com/user/repos: 403 Resource not accessible by integration`
- This is the same failure as on `lotterymigo/lotterymigo` (Nov/Dec 2026). The Muse GitHub App is not installed on the `lotterymigo` account with repo access.

### What Nabin needs to tap (his step, ~2 min)

1. Open https://github.com/apps/meta-muse-ai/installations/new
2. Sign in as the **lotterymigo** GitHub account.
3. Install the Muse GitHub App and select repositories — include `lotterymigo-app` (create it first in the dialog if offered, or let Muse create it after install) and `lotterymigo/lotterymigo`.
4. Come back to chat and say "app installed".

### After the install

- Muse creates `lotterymigo/lotterymigo-app` (private) and pushes local `main` (commit `9ed6337`) to it.
- Note: the connector's snapshot push only carries UTF-8 text files — the launcher PNG icons and `gradle-wrapper.jar` can't go that way. If the snapshot route is used, those binaries need a follow-up `git push` from a machine with git remote access, or re-adding via the GitHub web UI. A plain `git push` (once remote access works) carries everything.

## Codemagic — config verified, not yet connected

`codemagic.yaml` in the project root covers both platforms:

- `ios-workflow`: Flutter stable, Xcode latest, `flutter analyze` → `flutter build ipa --release` — artifact `build/ios/ipa/*.ipa` (TestFlight-ready).
- `android-workflow`: Flutter stable, Java 17, `flutter analyze` → `flutter build appbundle --release` — artifact `build/app/outputs/bundle/release/*.aab` (Play Store-ready).

### Nabin's Codemagic steps (after the repo is on GitHub)

1. Go to https://codemagic.io and **sign in with GitHub** using the `lotterymigo` account.
2. Add application → select the `lotterymigo/lotterymigo-app` repo (Codemagic reads `codemagic.yaml` automatically).
3. iOS signing (his steps, in Codemagic → Team settings → iOS code signing):
   - Apple Developer Program membership active ($99/yr) under his Apple ID.
   - Connect App Store Connect (API key) or upload certificate + provisioning profile; Codemagic can fetch them automatically once App Store Connect is connected.
   - Bundle ID to register in App Store Connect: `com.lotterymigo.lotterymigo`.
4. Android signing (Codemagic → Android code signing):
   - Upload a keystore or let Codemagic generate one (keep the generated keystore safe — losing it means a new app listing).
   - Play Console ($25 one-time) is paid separately, in the Play Console, not Codemagic.
5. Run the `android-workflow` first (no Apple signing needed) to prove the pipeline, then `ios-workflow`.

### Known codemagic.yaml caveats to check on first run

- iOS build uses `--export-options-plist=$HOME/export_options.plist`. Codemagic generates this file when automatic code signing is set up; if the first iOS build fails on "export options plist not found", set up automatic signing in Codemagic first, or add an `export_options.plist` to the repo.
- Android builds an `.aab` only (right for the Play Store). For a quick test install on his Android phone, add a `flutter build apk --release` step or run a second workflow later.
- Free tier is 500 macOS build minutes/month — enough for test builds.

## Do NOT do yet

- Do not publish anything to the Play Store or App Store.
- Do not handle Nabin's Apple credentials — he adds them himself in Codemagic/App Store Connect.
- Do not retry the GitHub create/push until the app install above is confirmed.

## 2026-12-07 21:47 MST — retry after reported app install: STILL 403
- Identity confirmed via connector: `lotterymigo` (id 339414239), reads work (search finds lotterymigo/lotterymigo).
- `lotterymigo/lotterymigo-app` still does not exist (404).
- `create_repository` via connector (approval granted): `POST https://api.github.com/user/repos: 403 Resource not accessible by integration` — identical to Nov/Dec failures.
- Local repo unchanged: main @ f89db78, 144 tracked files, clean.
- Meaning: the install as done does not grant this integration write/create access. Likely causes: installed on the wrong account, or the install selected only the existing `lotterymigo/lotterymigo` repo (repo creation needs the app installed on the account itself, not a repo-scoped selection).
- Fastest unblock: Nabin creates the empty repo `lotterymigo-app` himself on github.com/lotterymigo (public, no README), then selects it in the app install at https://github.com/apps/meta-muse-ai/installations/new — then the snapshot push can proceed.

## 2026-12-07 21:54 MST — Nabin asks "what about now?": STILL BLOCKED
- `lotterymigo/lotterymigo-app` still does not exist (404 via get_file_contents; search only finds `lotterymigo/lotterymigo`).
- One more `create_repository` attempt via connector (approval granted): `POST https://api.github.com/user/repos: 403 Resource not accessible by integration` — identical error, third time.
- Nothing was pushed; no files landed anywhere. `lotterymigo/lotterymigo` untouched. Local repo unchanged: main @ f89db78 (PUSH-STATUS.md itself has an uncommitted edit).
- Next step unchanged: Nabin creates the empty repo himself on github.com/lotterymigo, then selects it in the app install. The 403 means the integration still has no create/write access on this account — the install either went to a different account or was repo-scoped to the existing repo only.

## 2026-12-08 05:04 UTC — PUSHED ✅
- Nabin created the empty repo himself; snapshot push succeeded.
- Repo: https://github.com/lotterymigo/lotterymigo-app (public, main)
- Commit: 18b9084ce09069e721b7361fedf8bd6db12dbf7f ("LotteryMigo Flutter app — initial scaffold")
- Verified by reading back README.md, pubspec.yaml (v1.0.0+1), codemagic.yaml; head matches.
- 108 text files pushed. NOT carried (connector snapshot is UTF-8 only): 36 binary files — 5 Android launcher PNGs, 15 iOS app-icon PNGs, 3 iOS launch-image PNGs, 7 macOS icon PNGs, 5 web icons/favicon PNGs, 1 Windows app_icon.ico. Add via plain `git push` or GitHub web UI.
- Also not tracked locally (gitignored): android/gradle/wrapper/gradle-wrapper.jar — Codemagic Android build may need it added; check on first android-workflow run.
- lotterymigo/lotterymigo untouched. Next: Codemagic sign-in with GitHub (lotterymigo), add repo, set up signing.

## Codemagic readiness — Dec 7, 2026 (local commit 52e7303, NOT pushed yet)
- iOS export-options fix: added `ios_signing` block (distribution_type app_store,
  bundle_identifier com.lotterymigo.lotterymigo) + `xcode-project use-profiles`
  step before `flutter build ipa`. The plist path is now the Codemagic-documented
  /Users/builder/export_options.plist. The old flag failed because nothing
  generated the plist. Nabin's part: add the App Store Connect API key under
  Team settings > Integrations > Developer Portal (needs active $99/yr Apple
  Developer membership).
- Android: added `flutter build apk --release` step + .apk artifact (quick phone
  test install) alongside the .aab for the Play Store.
- gradle-wrapper.jar: FIXED — added `!gradle-wrapper.jar` to android/.gitignore
  and force-tracked the jar (Codemagic KB: "Always commit Gradle wrapper files").
  It was ignored by Flutter's default template, not missing.
- Missing icons: CONFIRMED still absent from GitHub (mipmap-xxxhdpi dir 404s).
  All 36 are Flutter DEFAULT icons (blue "F" logo) — they unblock the build but
  should be replaced with a real LotteryMigo logo before store submission.
  Do the builds BLOCK without them? YES — AndroidManifest references
  @mipmap/ic_launcher and the iOS AppIcon Contents.json references its files,
  so both builds fail until the icons land. Prepared `missing-icons.zip`
  (36 files, paths preserved, gitignored helper) for upload via GitHub web UI
  or a plain git push.
- Verified locally: `flutter analyze` clean (8 info-level deprecation notes only,
  exit 0), tests pass, `flutter build web` succeeds. No local APK/IPA attempted
  (gradle downloads proxy-blocked on this machine — known).
- Guide: CODEMAGIC-GUIDE.md (tap-by-tap: sign in as lotterymigo, add repo,
  iOS signing, Android keystore, run android-workflow first, then ios-workflow).
- Next: push local commit 52e7303 (+ CODEMAGIC-GUIDE.md + missing-icons.zip upload)
  to GitHub, then Nabin signs into Codemagic.

## 2026-12-08 ~05:55 UTC — Codemagic fixes pushed (text only)
- Snapshot push landed as commit a4d7b319ba12b087024ba5cf9597ecd41d6197e9 on main
  (5 files: .gitignore, CODEMAGIC-GUIDE.md, PUSH-STATUS.md,
  android/.gitignore, codemagic.yaml). First attempt was interrupted by a
  service restart and did NOT land (head stayed 18b9084); retry succeeded.
- Verified by reading back from GitHub: codemagic.yaml contains ios_signing
  block (distribution_type app_store), `xcode-project use-profiles`,
  /Users/builder/export_options.plist, `flutter build appbundle --release`
  AND `flutter build apk --release`.
- Divergence note: no plain `git push`/rebase was possible — the local repo
  has no git remote and the connector forbids credential-embedded git auth.
  The snapshot push is the reconciliation: it created a new commit on top of
  GitHub head 18b9084 with the contents of local commits 52e7303 + e5dea7e.
  Local git log still shows those commits; their file contents are now on
  GitHub in a4d7b31. No work lost on either side.
- NOT on GitHub (binary — connector carries UTF-8 text only; create_or_update_file
  also takes a text string, so binary upload via the connector is impossible):
  - android/gradle/wrapper/gradle-wrapper.jar (53 KB, tracked locally)
  - all 36 icons in missing-icons.zip (Flutter default blue-"F" icons)
  Verified absent by read-back: gradle-wrapper.jar and
  android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png both 404 on GitHub.
- Fallback for the binaries: upload via the GitHub web UI
  (repo > Add file > Upload files, preserving folder paths from
  missing-icons.zip; gradle-wrapper.jar to android/gradle/wrapper/), or a
  plain `git push` from a machine with git remote access.
- Next step: Nabin signs into Codemagic as lotterymigo, adds the repo, sets
  up signing, runs android-workflow first. NOTE: Codemagic builds will fail
  until the 36 icons land (AndroidManifest references @mipmap/ic_launcher;
  iOS AppIcon Contents.json references its files). gradle-wrapper.jar may
  also be needed for the Android build — Codemagic can regenerate the
  wrapper, but committing it is the documented-safe path.
