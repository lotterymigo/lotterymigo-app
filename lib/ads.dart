// AdMob placeholder — DISABLED on purpose.
// Live ads need: (1) a published app, (2) a real AdMob account + production
// ad unit IDs, (3) a store-policy check (stats tool only, no ticket sales).
// Until then, showAds stays false and no ad SDK is even linked, so the app
// can never serve a live ad by accident. To enable later: add the
// google_mobile_ads package, fill the production IDs from
// admob.config.json in the web repo, and set showAds = true.

class AdsConfig {
  static const bool showAds = false;

  /// Google's public demo IDs from the web repo's admob.config.json
  /// (test only — they never earn money). Production IDs are intentionally
  /// blank here; fill them only after the app is published and the AdMob
  /// account is approved for it.
  static const String androidAppId = '';
  static const String iosAppId = '';
  static const String androidBannerId = '';
  static const String iosBannerId = '';
}
