import 'dart:io';
import 'dart:isolate';

import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/domain/recent_file.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// A file copied into app storage: its content id and size.
typedef StoredFile = ({String id, int sizeBytes});

/// Keeps private copies of opened documents and the index that lists them.
///
/// Copies live in one directory inside application support, each named after
/// its content id. The index lives in shared preferences.
class RecentsRepository {
  new(this._prefs, this._directory);

  static const String indexKey = 'recents.v1';

  final SharedPreferencesWithCache _prefs;
  final Directory _directory;

  /// Where the stored copy of [file] is.
  String pathOf(RecentFile file) =>
      p.join(_directory.path, '${file.id}.${_storedExtension(file.name)}');

  /// Reads the index and brings it back in line with what is on disk:
  /// entries whose copy is gone are dropped, and copies without an entry are
  /// deleted.
  Future<List<RecentFile>> load() async {
    final indexed = decodeRecents(_prefs.getString(indexKey));
    final onDisk = <String, File>{};
    if (_directory.existsSync()) {
      await for (final entity in _directory.list()) {
        if (entity is File) {
          onDisk[p.basenameWithoutExtension(entity.path)] = entity;
        }
      }
    }
    final kept = [
      for (final file in indexed)
        if (onDisk.remove(file.id) != null) file,
    ];
    for (final orphan in onDisk.values) {
      await orphan.delete();
    }
    if (kept.length != indexed.length) await save(kept);
    return kept;
  }

  /// Copies [source] into storage, off the main isolate.
  ///
  /// Files of an unsupported type or over the size limit are rejected before
  /// any bytes are copied.
  Future<Result<StoredFile>> store(DocumentSource source) {
    if (!isOpenableDocumentName(source.name)) {
      return Future.value(const Err(UnsupportedFileType()));
    }
    final sourcePath = source.path;
    final directory = _directory.path;
    final extension = _storedExtension(source.name);
    return Isolate.run(
      () => _store(sourcePath, directory, maxDocumentBytes, extension),
    );
  }

  Future<void> save(List<RecentFile> files) =>
      _prefs.setString(indexKey, encodeRecents(files));

  /// Deletes the stored copies of [files]. Missing copies are ignored.
  Future<void> delete(Iterable<RecentFile> files) async {
    for (final file in files) {
      final copy = File(pathOf(file));
      if (copy.existsSync()) await copy.delete();
    }
  }
}

/// Suffix of the stored copy. The copy of any text-like document is kept as
/// `.md`; a PDF keeps `.pdf` so the viewer choice survives a relaunch.
String _storedExtension(String name) => isPdfDocumentName(name) ? 'pdf' : 'md';

Result<StoredFile> _store(
  String sourcePath,
  String directory,
  int maxBytes,
  String extension,
) {
  try {
    final source = File(sourcePath);
    final size = source.lengthSync();
    if (size > maxBytes) {
      return Err(FileTooLarge(sizeBytes: size, limitBytes: maxBytes));
    }
    final bytes = source.readAsBytesSync();
    // The file can grow between the size check and the read.
    if (bytes.length > maxBytes) {
      return Err(FileTooLarge(sizeBytes: bytes.length, limitBytes: maxBytes));
    }
    final id = contentId(bytes);
    final copy = File(p.join(directory, '$id.$extension'));
    if (!copy.existsSync()) {
      copy.parent.createSync(recursive: true);
      copy.writeAsBytesSync(bytes, flush: true);
    }
    return Ok((id: id, sizeBytes: bytes.length));
  } on FileSystemException {
    return const Err(FileUnreadable());
  }
}
