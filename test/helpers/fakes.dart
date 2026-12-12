import 'dart:async';

import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/data/document_picker.dart';
import 'package:mdviewer/features/library/data/recents_repository.dart';
import 'package:mdviewer/features/library/domain/recent_file.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';

/// In-memory stand-in for the repository, which does real file I/O that
/// never completes under the fake clock of a widget test.
class FakeRecentsRepository implements RecentsRepository {
  new({List<RecentFile> initial = const [], this.storeResult})
    : saved = initial;

  /// What the index currently holds.
  List<RecentFile> saved;

  /// Fixed result for [store]; when null every store succeeds.
  Result<StoredFile>? storeResult;

  final List<DocumentSource> stored = [];
  final List<RecentFile> deleted = [];

  /// Repository calls in the order they were made.
  final List<String> calls = [];

  /// When set, [load] waits for it, like a slow first read of the index.
  Completer<void>? loadGate;

  /// When set, [store] waits for it, like a slow copy of a large file.
  Completer<void>? storeGate;

  @override
  String pathOf(RecentFile file) => '/recents/${file.id}.md';

  @override
  Future<List<RecentFile>> load() async {
    calls.add('load');
    await loadGate?.future;
    return saved;
  }

  @override
  Future<Result<StoredFile>> store(DocumentSource source) async {
    calls.add('store');
    await storeGate?.future;
    stored.add(source);
    return storeResult ??
        Ok((id: contentId(source.path.codeUnits), sizeBytes: 123));
  }

  @override
  Future<void> save(List<RecentFile> files) async {
    calls.add('save');
    saved = files;
  }

  @override
  Future<void> delete(Iterable<RecentFile> files) async {
    calls.add('delete');
    deleted.addAll(files);
  }
}

class FakeDocumentPicker implements DocumentPicker {
  new(this._pick);

  final Future<DocumentSource?> Function() _pick;
  int cleared = 0;

  @override
  Future<DocumentSource?> pick() => _pick();

  @override
  Future<void> clearTemporaryFiles() async => cleared++;
}

RecentFile recentFile(int n, {String? name}) => RecentFile(
  id: n.toRadixString(16).padLeft(16, '0'),
  name: name ?? 'file$n.md',
  sizeBytes: 1536,
  // Noon UTC: the same calendar day in nearly every time zone.
  openedAt: DateTime.utc(2026, 11, n, 12),
);
