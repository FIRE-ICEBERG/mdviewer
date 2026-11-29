import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/data/recents_repository.dart';
import 'package:mdviewer/features/library/domain/recent_file.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/test_preferences.dart';

void main() {
  late Directory tmp;
  late Directory storage;
  late SharedPreferencesWithCache prefs;
  late RecentsRepository repository;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('mdviewer_recents');
    storage = Directory('${tmp.path}/support/recents');
    prefs = await testPreferences();
    repository = RecentsRepository(prefs, storage);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  File source(String name, String content) =>
      File('${tmp.path}/$name')..writeAsStringSync(content);

  RecentFile recentFor(StoredFile stored, String name) => RecentFile(
    id: stored.id,
    name: name,
    sizeBytes: stored.sizeBytes,
    openedAt: DateTime.utc(2026),
  );

  Future<StoredFile> store(String name, String content) async {
    final result = await repository.store((
      path: source(name, content).path,
      name: name,
    ));
    return (result as Ok<StoredFile>).value;
  }

  List<String> storedNames() => storage.existsSync()
      ? (storage.listSync().map((e) => e.uri.pathSegments.last).toList()
          ..sort())
      : [];

  group('store', () {
    test('copies the file into storage under its content id', () async {
      final stored = await store('notes.md', '# Notes');

      expect(stored.id, contentId('# Notes'.codeUnits));
      expect(stored.sizeBytes, 7);
      final copy = File(repository.pathOf(recentFor(stored, 'notes.md')));
      expect(copy.readAsStringSync(), '# Notes');
      expect(copy.parent.path, storage.path);
    });

    test('keeps the copy when the original is deleted', () async {
      final original = source('notes.md', '# Notes');
      final result = await repository.store((
        path: original.path,
        name: 'notes.md',
      ));
      original.deleteSync();

      final stored = (result as Ok<StoredFile>).value;
      expect(
        File(repository.pathOf(recentFor(stored, 'notes.md'))).existsSync(),
        isTrue,
      );
    });

    test('stores identical content once', () async {
      final first = await store('a.md', 'same');
      final second = await store('b.md', 'same');

      expect(second.id, first.id);
      expect(storedNames(), ['${first.id}.md']);
    });

    test('stores different content separately', () async {
      await store('a.md', 'one');
      await store('a.md', 'two');

      expect(storedNames(), hasLength(2));
    });

    test('rejects an unsupported file type without copying', () async {
      final result = await repository.store((
        path: source('a.docx', 'x').path,
        name: 'a.docx',
      ));

      expect((result as Err<StoredFile>).failure, isA<UnsupportedFileType>());
      expect(storedNames(), isEmpty);
    });

    test('stores a PDF with a .pdf suffix that pathOf finds again', () async {
      final stored = await store('scan.pdf', '%PDF-fake');

      expect(storedNames(), ['${stored.id}.pdf']);
      final copy = File(repository.pathOf(recentFor(stored, 'scan.pdf')));
      expect(copy.readAsStringSync(), '%PDF-fake');
    });

    test('load keeps a stored PDF', () async {
      final a = recentFor(await store('scan.pdf', '%PDF-fake'), 'scan.pdf');
      await repository.save([a]);

      final reloaded = RecentsRepository(prefs, storage);
      expect(await reloaded.load(), [a]);
      expect(storedNames(), ['${a.id}.pdf']);
    });

    test('rejects a file over 10 MB without copying', () async {
      final big = File('${tmp.path}/big.md');
      big.openSync(mode: FileMode.write)
        ..truncateSync(maxDocumentBytes + 1)
        ..closeSync();

      final result = await repository.store((path: big.path, name: 'big.md'));

      expect((result as Err<StoredFile>).failure, isA<FileTooLarge>());
      expect(storedNames(), isEmpty);
    });

    test('reports a missing file as unreadable', () async {
      final result = await repository.store((
        path: '${tmp.path}/nope.md',
        name: 'nope.md',
      ));

      expect((result as Err<StoredFile>).failure, isA<FileUnreadable>());
    });
  });

  group('index', () {
    test('load returns what save stored, in order', () async {
      final a = recentFor(await store('a.md', 'a'), 'a.md');
      final b = recentFor(await store('b.md', 'b'), 'b.md');
      await repository.save([b, a]);

      final reloaded = RecentsRepository(prefs, storage);
      expect(await reloaded.load(), [b, a]);
    });

    test('load is empty on first launch', () async {
      expect(await repository.load(), isEmpty);
    });

    test('load drops entries whose file is gone and saves the fix', () async {
      final a = recentFor(await store('a.md', 'a'), 'a.md');
      final b = recentFor(await store('b.md', 'b'), 'b.md');
      await repository.save([a, b]);
      File(repository.pathOf(a)).deleteSync();

      expect(await repository.load(), [b]);
      expect(decodeRecents(prefs.getString(RecentsRepository.indexKey)), [b]);
    });

    test('load deletes stored files that are not in the index', () async {
      final a = recentFor(await store('a.md', 'a'), 'a.md');
      await store('orphan.md', 'orphan');
      await repository.save([a]);

      await repository.load();

      expect(storedNames(), ['${a.id}.md']);
    });

    test('load survives a corrupt index', () async {
      await prefs.setString(RecentsRepository.indexKey, '{broken');
      await store('a.md', 'a');

      expect(await repository.load(), isEmpty);
      expect(storedNames(), isEmpty);
    });
  });

  test('delete removes the stored copies', () async {
    final a = recentFor(await store('a.md', 'a'), 'a.md');
    final b = recentFor(await store('b.md', 'b'), 'b.md');

    await repository.delete([a]);

    expect(storedNames(), ['${b.id}.md']);
  });

  test('delete ignores files that are already gone', () async {
    final a = recentFor(await store('a.md', 'a'), 'a.md');
    File(repository.pathOf(a)).deleteSync();

    await repository.delete([a]);
  });
}
