import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../utils/app_logger.dart';

/// Keeps a crash inside a WebView from closing the whole app on Android.
///
/// A page runs in a process of its own. When that process dies, usually for
/// want of memory, Android closes the app as well unless somebody answers for
/// it, and `webview_flutter` has no way to. `WebViewGuard.kt` answers, and says
/// so here; the WebView itself is finished and must be replaced.
abstract final class WebViewGuard {
  static const MethodChannel _channel = MethodChannel(
    'islamic_app/webview_guard',
  );

  static final Map<int, void Function({required bool crashed})> _watching = {};

  /// Calls [onGone] once if [controller]'s page dies. Returns the way to stop
  /// watching. Does nothing off Android. Call it after setting the
  /// controller's navigation delegate, which would replace the guard.
  static VoidCallback watch(
    WebViewController controller,
    void Function({required bool crashed}) onGone,
  ) {
    final platform = controller.platform;
    if (platform is! AndroidWebViewController) {
      return () {};
    }
    final id = platform.webViewIdentifier;
    _watching[id] = onGone;
    _channel.setMethodCallHandler(handle);
    _channel.invokeMethod<bool>('guard', id).catchError((Object e) {
      AppLogger.warning('WebView guard unavailable: $e');
      return false;
    });
    return () => _watching.remove(id);
  }

  @visibleForTesting
  static Map<int, void Function({required bool crashed})> get watching =>
      _watching;

  @visibleForTesting
  static Future<void> handle(MethodCall call) async {
    if (call.method != 'gone') {
      return;
    }
    final arguments = (call.arguments as Map).cast<String, Object?>();
    final crashed = arguments['crashed'] == true;
    AppLogger.warning(
      'A WebView page ended: ${crashed ? 'crashed' : 'out of memory'}',
    );
    _watching.remove(arguments['id'])?.call(crashed: crashed);
  }
}
