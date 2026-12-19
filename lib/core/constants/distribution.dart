/// Where this build is distributed, fixed at compile time.
///
/// The same code ships two ways:
///
/// * **GitHub** (the default): the APK from the project's releases. It checks
///   GitHub for a newer APK and installs it itself.
/// * **Google Play**: built with `--dart-define=STORE=play` and the
///   `FAJR_STORE=play` environment variable (which strips the self-install
///   permission from the manifest). Play forbids an app it distributes from
///   updating itself by any other route, so this build never touches GitHub
///   for updates and asks Play instead.
library;

class AppDistribution {
  AppDistribution._();

  static const String _store = String.fromEnvironment('STORE');

  /// True for the build uploaded to Google Play.
  static const bool isPlayStore = _store == 'play';

  /// The app's listing, for "rate" and "update" fallbacks.
  static const String packageName = 'com.if12is.fajr';
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=$packageName';
}
