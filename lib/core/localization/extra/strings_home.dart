/// Extra UI strings for the home shell, dashboard and wird tab.
///
/// This file exists so parallel work never has to touch the 2,900-line
/// `app_localizations.dart`. Add keys here, in **both** maps, and read them
/// through the usual `tr` call exactly like any other string:
///
/// ```dart
/// const Map<String, String> kEnHome = {'home_my_key': 'My text'};
/// const Map<String, String> kArHome = {'home_my_key': 'نصي'};
/// ```
///
/// Rules (enforced by `test/localization_keys_test.dart`):
///  * every key is in both maps;
///  * a key must not already exist in the base dictionary or in another extra
///    file — extras never override silently (debug builds assert);
///  * keep keys `snake_case` and prefixed by the feature to stay unique.
library;

const Map<String, String> kEnHome = {};

const Map<String, String> kArHome = {};
