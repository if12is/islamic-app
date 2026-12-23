import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/services/webview_guard.dart';

void main() {
  tearDown(WebViewGuard.watching.clear);

  test('the page that died is told once, and no other', () async {
    final heard = <String>[];
    WebViewGuard.watching[1] =
        ({required crashed}) => heard.add('one $crashed');
    WebViewGuard.watching[2] =
        ({required crashed}) => heard.add('two $crashed');

    const gone = MethodCall('gone', {'id': 2, 'crashed': false});
    await WebViewGuard.handle(gone);
    await WebViewGuard.handle(gone);

    expect(heard, ['two false']);
    expect(WebViewGuard.watching.keys, [1]);
  });

  test('a page nobody watches any more is no error', () async {
    await WebViewGuard.handle(
      const MethodCall('gone', {'id': 9, 'crashed': true}),
    );
    await WebViewGuard.handle(const MethodCall('other'));
  });
}
