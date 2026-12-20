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

  /// The Google Play edition's id. `com.if12is.fajr`, the GitHub APK's id,
  /// was already taken on Play by another account, so the Play edition is
  /// `com.if12is.alfajr` (set in android/app/build.gradle.kts).
  static const String playPackageName = 'com.if12is.alfajr';

  /// The GitHub APK's id.
  static const String githubPackageName = 'com.if12is.fajr';

  /// This build's id.
  static const String packageName =
      isPlayStore ? playPackageName : githubPackageName;

  /// The app's Play listing, for "rate" and "update" fallbacks. Always the
  /// Play edition: the GitHub id on Play is someone else's app.
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=$playPackageName';
}
