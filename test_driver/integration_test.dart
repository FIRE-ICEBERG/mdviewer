import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

String get _shotDir => Platform.environment['SHOT_DIR'] ?? 'build/screenshots';

/// Writes each screenshot the app test takes to `$SHOT_DIR/<name>.png`.
///
/// Mobile devices send bytes through `onScreenshot`. macOS cannot capture
/// natively, so the test puts base64 PNGs in `reportData['macos_screenshots']`.
Future<void> main() => integrationDriver(
  onScreenshot: (name, bytes, [args]) async {
    final file = File('$_shotDir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
    return true;
  },
  responseDataCallback: (data) async {
    final shots = data?['macos_screenshots'];
    if (shots is! Map<String, Object?>) return;
    for (final MapEntry(:key, :value) in shots.entries) {
      if (value is! String) continue;
      final file = File('$_shotDir/$key.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(base64Decode(value));
    }
  },
);
