# LotteryMigo — Flutter app (Android + iOS)

Stats-only lottery data and number tools, mirroring [lotterymigo.com](https://lotterymigo.com).
**No ticket sales, no real-money play, no win guarantees.** Every numbers
screen carries the 18+ / play-responsibly disclaimer.

## What is built (scaffold, v1.0.0+1)

| Tab | Feature | Data source |
|---|---|---|
| Home | Jackpot banner + next-draw countdown + latest 5 draws per game | Live `lotterymigo.com/data/jackpots.json` + `draws.json`, bundled sample fallback |
| Generate | 5 quick-pick sets, or "Seen more often" (most-frequent balls from the loaded archive) | Real archive frequencies — never invented |
| Drum | Animated draw simulation (balls shuffle, settle one by one) | Random, labelled as simulation only |
| Heatmap | Per-number frequency heatmap + most/least drawn | Computed from loaded draws |
| Checker | Enter your 6 numbers, see matches across loaded draws | Loaded draws only; stats check, not a prize claim |
| Saved | Favorites saved on-device (SharedPreferences) | Local only for now |

- **Data:** the app fetches `https://www.lotterymigo.com/data/draws.json`
  and `.../jackpots.json` first (same files the website uses, 8s timeout).
  If offline it uses `assets/data/sample_draws.json` — the most recent
  60 draws per game, copied **verbatim** from the site's own data file
  (2026-11-12 snapshot). A "Live data" / "Offline sample" chip on Home
  shows which one is in use. No draw numbers are invented anywhere.
- **Ads: DISABLED.** `lib/ads.dart` has `showAds = false` and no ad SDK
  is linked, so the app cannot serve a live ad by accident. Live AdMob
  needs a published app + an AdMob account + production unit IDs (the web
  repo's `admob.config.json` has test IDs only). See "Monetization" below.
- **Package IDs:** Android `com.lotterymigo.lotterymigo`, iOS bundle ID
  `com.lotterymigo.lotterymigo`.

## Tonight's checklist — Nabin's own steps, in order

Nabin corrected Dec 7 (same call): he is **unsure whether he has a Play
Store account** — that must be checked/created ($25 one-time). He **does**
have an Apple account via his iPhone Apple ID, but that is not the same as
the paid Apple Developer Program membership ($99/yr) needed to submit —
confirm the paid membership is active before submitting:

1. **Confirm store accounts are active**
   - Google Play Console: https://play.google.com/console — $25 one-time.
     App must be created here with the package name above.
   - Apple Developer: https://developer.apple.com/account — $99/year.
     Membership must be active to submit to the App Store.
2. **Put this code in git + connect Codemagic** (free tier, no Mac needed)
   - Push `~/workspace/lotterymigo-app/` to a GitHub repo.
   - Sign in at https://codemagic.io with GitHub, add the repo.
   - iOS signing in Codemagic: connect App Store Connect so it can fetch
     your certificate + provisioning profile automatically (or upload them).
   - Android signing: upload a keystore in Codemagic, or let it generate one.
     **Keep the keystore + passwords safe — losing them means you can never
     update the Play Store app under the same package name.**
3. **Run the first cloud builds** — Codemagic workflows in `codemagic.yaml`:
   `ios-workflow` (builds `.ipa`) and `android-workflow` (builds `.aab`).
   Download and install the test builds on your own phones first.
4. **Test on your phones** (before any store submission)
   - Android: install the APK/AAB test build, check all 6 tabs, offline mode
     (airplane mode → "Offline sample" chip), ticket checker, favorites.
   - iPhone: install via TestFlight (Codemagic can publish the .ipa there).
5. **Store listings (you do these — Muse cannot submit for you)**
   - Both stores: app name, description ("stats & data tool — does not
     sell tickets"), screenshots, privacy policy URL
     (https://lotterymigo.com/privacy.html), 18+ / gambling-content
     questionnaire. Answer honestly: **no ticket purchase in-app, no
     real-money play, stats only.** Apple and Google both treat lottery
     apps carefully — a stats tool is the safest category; do not claim
     it sells or predicts anything.
   - Google Play: content rating questionnaire, data-safety form.
   - App Store: App Store Connect listing + TestFlight internal testers first.
6. **Only after the app is published: ads**
   - Create an AdMob account, create the app there, get production unit IDs,
     put them in `lib/ads.dart` + the Android/iOS manifest entries, set
     `showAds = true`. Do NOT use test IDs in production and do NOT click
     your own ads.
   - AdMob and both stores can restrict lottery/gambling content — if AdMob
     refuses the app, the fallback is no ads (or a different network that
     allows stats tools). Do not fight the policy; the app works without ads.

## Later (not tonight)

- **Firebase** (per the $0 stack in `~/workspace/app-building/flutter-firebase-stack.md`):
  create a Firebase project, add `firebase_auth` + `cloud_firestore`,
  sync Favorites across devices, sign-in with Google. Local storage works
  until then.
- **Fresh data:** the bundled sample is a Nov 12 snapshot. The live JSON
  keeps it fresh while online; consider a scheduled job to refresh the
  bundled sample weekly so offline mode stays recent.
- **Printable Number Ideas:** the website's print sheet is not in the app
  yet — a future screen can render the same rows (5 balls + labelled
  Powerball/Mega Ball, game, date, disclaimer).

## Verify locally

```bash
export PATH="$HOME/flutter-sdk/bin:$PATH"
cd ~/workspace/lotterymigo-app
flutter pub get
flutter analyze        # must be clean
flutter build web      # smoke test (no Android SDK needed here)
flutter build apk --debug   # needs Android SDK + JDK (not installed in this VM)
```

Note: this VM has no Android SDK / JDK, so the APK build cannot run here —
Codemagic (above) is the build path for Android too. `flutter analyze` and
`flutter build web` are the checks that run locally.

**Local APK attempt (Dec 7, 2026 — blocked, documented):** Flutter SDK,
JDK 17 and the Android SDK (platform-tools, android-34, build-tools 34)
were installed in this VM (`~/flutter-sdk`, `~/jdk17`, `~/android-sdk`),
and the Gradle 9.5.0 distribution was fetched, so the toolchain is ready.
The debug APK still cannot build here because the VM's egress proxy
answers Java/Gradle HTTPS requests with "Other TCP connections is turned
off for this assistant" — Gradle's HTTP client gets its connections reset
(curl works, Java does not). Concretely the build dies resolving the
`org.gradle.kotlin.kotlin-dsl:6.5.7` plugin for Flutter's own Gradle
tooling. Two other local quirks were found and fixed along the way (kept
here so the next attempt doesn't repeat them): Java's `user.home` is
`/root`, so Gradle config belongs in `/root/.gradle/`, not `~/.gradle/`;
and Gradle's daemon client needs `-Djava.net.preferIPv4Stack=true` to talk
to its daemon on loopback. If someone retries locally, the remaining work
is to serve AGP 9.3.1 + Kotlin 2.4.20 + the kotlin-dsl plugin from a local
Maven repo (downloaded with curl) and point `android/settings.gradle.kts`
at it — or simply use Codemagic, which is the intended path.
