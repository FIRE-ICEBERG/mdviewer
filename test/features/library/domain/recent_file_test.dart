import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/features/library/domain/recent_file.dart';

RecentFile file(int n, {String? name, int day = 1}) => RecentFile(
  id: n.toRadixString(16).padLeft(16, '0'),
  name: name ?? 'file$n.md',
  sizeBytes: 100 + n,
  openedAt: DateTime.utc(2026, 1, day),
);

void main() {
  group('touchRecent', () {
    test('puts a new file first', () {
      final update = touchRecent([file(1), file(2)], file(3));

      expect(update.files, [file(3), file(1), file(2)]);
      expect(update.evicted, isEmpty);
    });

    test('moves an already listed file to the front without duplicating', () {
      final reopened = file(2, name: 'renamed.md', day: 9);

      final update = touchRecent([file(1), file(2), file(3)], reopened);

      expect(update.files, [reopened, file(1), file(3)]);
      expect(update.files.first.name, 'renamed.md');
      expect(update.evicted, isEmpty);
    });

    test('keeps at most 20 files and evicts the least recent', () {
      final full = [for (var n = 20; n >= 1; n--) file(n)];

      final update = touchRecent(full, file(21));

      expect(update.files, hasLength(maxRecentFiles));
      expect(update.files.first, file(21));
      expect(update.files.last, file(2));
      expect(update.evicted, [file(1)]);
    });

    test('reopening a listed file in a full list evicts nothing', () {
      final full = [for (var n = 20; n >= 1; n--) file(n)];

      final update = touchRecent(full, file(1));

      expect(update.files, hasLength(20));
      expect(update.files.first, file(1));
      expect(update.evicted, isEmpty);
    });

    test('does not modify its input and returns unmodifiable lists', () {
      final input = [file(1)];

      final update = touchRecent(input, file(2));

      expect(input, [file(1)]);
      expect(() => update.files.add(file(3)), throwsUnsupportedError);
    });
  });

  group('removeRecent', () {
    test('removes the file with the given id', () {
      expect(removeRecent([file(1), file(2), file(3)], file(2).id), [
        file(1),
        file(3),
      ]);
    });

    test('ignores an unknown id', () {
      expect(removeRecent([file(1)], file(9).id), [file(1)]);
    });
  });

  group('index encoding', () {
    test('round-trips', () {
      final files = [file(3, name: '한글 파일.md'), file(1)];

      expect(decodeRecents(encodeRecents(files)), files);
    });

    test('decodes nothing from missing or corrupt data', () {
      expect(decodeRecents(null), isEmpty);
      expect(decodeRecents(''), isEmpty);
      expect(decodeRecents('not json'), isEmpty);
      expect(decodeRecents('{"a": 1}'), isEmpty);
      expect(decodeRecents('42'), isEmpty);
    });

    test('skips malformed entries and keeps the valid ones', () {
      final source = jsonEncode([
        file(1).toJson(),
        {'id': 'abc'},
        'garbage',
        {...file(2).toJson(), 'size': 'big'},
        file(3).toJson(),
      ]);

      expect(decodeRecents(source), [file(1), file(3)]);
    });

    test('rejects ids that are not content ids', () {
      // The id becomes a file name, so it must never carry a path.
      final source = jsonEncode([
        {...file(1).toJson(), 'id': '../../etc/passwd'},
        {...file(2).toJson(), 'id': 'ABCDEF0123456789'},
        {...file(3).toJson(), 'id': 'abc'},
      ]);

      expect(decodeRecents(source), isEmpty);
    });

    test('drops duplicate ids, keeping the first', () {
      final source = jsonEncode([
        file(1).toJson(),
        file(1, name: 'again.md').toJson(),
      ]);

      expect(decodeRecents(source), [file(1)]);
    });
  });

  group('contentId', () {
    test('matches the FNV-1a 64-bit reference values', () {
      expect(contentId(const []), 'cbf29ce484222325');
      expect(contentId('a'.codeUnits), 'af63dc4c8601ec8c');
      expect(contentId('foobar'.codeUnits), '85944171f73967e8');
    });

    test('is 16 lowercase hex digits', () {
      expect(contentId([0, 255, 128]), matches(RegExp(r'^[0-9a-f]{16}$')));
    });

    test('differs for different content', () {
      expect(contentId('# a'.codeUnits), isNot(contentId('# b'.codeUnits)));
    });
  });

  test('formatFileSize uses the largest fitting unit', () {
    expect(formatFileSize(0), '0 B');
    expect(formatFileSize(1023), '1023 B');
    expect(formatFileSize(1024), '1.0 KB');
    expect(formatFileSize(1536), '1.5 KB');
    expect(formatFileSize(5 * 1024 * 1024), '5.0 MB');
  });
}
