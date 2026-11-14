import 'dart:convert';

import 'package:meta/meta.dart';

/// Most files the recent list keeps.
const int maxRecentFiles = 20;

final _contentIdPattern = RegExp(r'^[0-9a-f]{16}$');

/// A document the reader opened, kept as a private copy in app storage.
@immutable
final class RecentFile {
  const new({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.openedAt,
  });

  /// [contentId] of the file's bytes. Also the name of the stored copy.
  final String id;

  /// File name as the reader knows it.
  final String name;
  final int sizeBytes;
  final DateTime openedAt;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'size': sizeBytes,
    'openedAt': openedAt.millisecondsSinceEpoch,
  };

  /// Null unless [json] is a well-formed entry with a valid content id.
  static RecentFile? fromJson(Object? json) => switch (json) {
    {
      'id': final String id,
      'name': final String name,
      'size': final int size,
      'openedAt': final int openedAt,
    }
        when _contentIdPattern.hasMatch(id) =>
      RecentFile(
        id: id,
        name: name,
        sizeBytes: size,
        openedAt: DateTime.fromMillisecondsSinceEpoch(openedAt, isUtc: true),
      ),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is RecentFile &&
      other.id == id &&
      other.name == name &&
      other.sizeBytes == sizeBytes &&
      other.openedAt.isAtSameMomentAs(openedAt);

  @override
  int get hashCode =>
      Object.hash(id, name, sizeBytes, openedAt.millisecondsSinceEpoch);
}

/// A recent list after an update, plus the files that fell off its end.
typedef RecentsUpdate = ({List<RecentFile> files, List<RecentFile> evicted});

/// Puts [file] first in [files]. A file already listed under the same id is
/// replaced, and anything beyond [max] is returned as evicted.
RecentsUpdate touchRecent(
  List<RecentFile> files,
  RecentFile file, {
  int max = maxRecentFiles,
}) {
  final next = [file, ...files.where((other) => other.id != file.id)];
  return (
    files: List.unmodifiable(next.take(max)),
    evicted: List.unmodifiable(next.skip(max)),
  );
}

List<RecentFile> removeRecent(List<RecentFile> files, String id) =>
    List.unmodifiable(files.where((file) => file.id != id));

String encodeRecents(List<RecentFile> files) =>
    jsonEncode([for (final file in files) file.toJson()]);

/// Decodes a stored index. Missing, corrupt or tampered data yields fewer
/// entries, never an error.
List<RecentFile> decodeRecents(String? source) {
  if (source == null) return const [];
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    return const [];
  }
  if (decoded is! List<Object?>) return const [];
  final seen = <String>{};
  return [
    for (final item in decoded)
      if (RecentFile.fromJson(item) case final file? when seen.add(file.id))
        file,
  ];
}

/// Identifies a file by its content: 64-bit FNV-1a as 16 hex digits.
///
/// Used to recognise a file that is opened again, not for security.
// ponytail: non-cryptographic 64-bit hash. Collisions among 20 files are not
// a practical concern; switch to SHA-256 if ids ever leave the device.
String contentId(List<int> bytes) {
  // Exact on the Dart VM. The app targets iOS and Android only, never the web.
  // ignore: avoid_js_rounded_ints
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  final high = (hash >>> 32).toRadixString(16).padLeft(8, '0');
  final low = (hash & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return '$high$low';
}

/// Human-readable size such as "1.5 KB".
String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
