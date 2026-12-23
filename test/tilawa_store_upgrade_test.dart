import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/features/quran/data/services/tilawa_store.dart';

void main() {
  test(
    'the runtime is moved up from the old listener, the rest goes',
    () async {
      final base = await Directory.systemTemp.createTemp('tilawa');
      addTearDown(() => base.delete(recursive: true));
      final old = Directory('${base.path}/v1');
      final current = Directory('${base.path}/v3')..createSync();
      final runtime =
          TilawaStore.shared.where((f) => f.path.contains('.mjs')).single;
      File('${old.path}/${runtime.path}')
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(runtime.bytes, 1));
      // Cut short: not worth keeping.
      final wasm =
          TilawaStore.shared.where((f) => f.path.contains('.wasm')).single;
      File('${old.path}/${wasm.path}').writeAsBytesSync([1]);
      File('${old.path}/models/spliced-clean-lite/1-int8/model.onnx')
        ..createSync(recursive: true)
        ..writeAsBytesSync([1]);

      await TilawaStore.adoptRuntime(old, current);

      expect(
        File('${current.path}/${runtime.path}').lengthSync(),
        runtime.bytes,
      );
      expect(File('${current.path}/${wasm.path}').existsSync(), isFalse);
      expect(old.existsSync(), isFalse);
    },
  );

  test('the listener bundle, its versions and its privacy agree', () {
    final package =
        jsonDecode(File('tool/tilawa/package.json').readAsStringSync())
            as Map<String, dynamic>;
    final wanted = package['dependencies'] as Map<String, dynamic>;
    expect(wanted['onnxruntime-web'], TilawaStore.ortVersion);

    final host = File('assets/tilawa/host.js').readAsStringSync();
    for (final file in TilawaStore.files.where(
      (f) => f.path.endsWith('.onnx'),
    )) {
      // The library checks the model against this sum, so a bundle built for
      // other models would refuse what the app downloads.
      expect(host, contains(file.sha256), reason: file.path);
    }
    // The library sends usage counts to its authors unless told not to, and
    // the app says nothing leaves the phone.
    expect(
      File('tool/tilawa/src/host.js').readAsStringSync(),
      contains('telemetry: false'),
    );
    expect(host, matches(RegExp(r'telemetry:!1|telemetry:false')));
  });
}
