import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/features/library/data/document_picker.dart';

void main() {
  group('pickerFiltersByExtension', () {
    test('filters by extension on iOS and macOS only', () {
      expect(pickerFiltersByExtension(TargetPlatform.iOS), isTrue);
      expect(pickerFiltersByExtension(TargetPlatform.macOS), isTrue);
      expect(pickerFiltersByExtension(TargetPlatform.android), isFalse);
    });
  });
}
