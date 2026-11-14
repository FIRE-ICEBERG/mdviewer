import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';

/// Largest file the viewer opens.
const int maxDocumentBytes = 10 * 1024 * 1024;

const supportedDocumentExtensions = ['md', 'markdown', 'txt'];

/// Whether [name] has one of the [supportedDocumentExtensions].
bool isSupportedDocumentName(String name) {
  final dot = name.lastIndexOf('.');
  return dot > 0 &&
      supportedDocumentExtensions.contains(
        name.substring(dot + 1).toLowerCase(),
      );
}

/// Reads and parses the Markdown file at [path] on a background isolate.
///
/// Files larger than [maxBytes] are rejected before being read. Bytes that
/// are not valid UTF-8 become U+FFFD instead of failing.
///
/// When [cancel] completes first, the isolate is killed, so a hostile file
/// does not keep parsing after its viewer is gone, and the returned future
/// fails with a [StateError].
Future<Result<ParsedDocument>> loadDocument(
  String path, {
  int maxBytes = maxDocumentBytes,
  Future<void>? cancel,
}) async {
  final port = ReceivePort();
  final isolate = await Isolate.spawn(
    _loadAndExit,
    (port.sendPort, path, maxBytes),
    onError: port.sendPort,
    onExit: port.sendPort,
  );
  unawaited(
    cancel?.then((_) {
      isolate.kill(priority: Isolate.immediate);
      port.close();
    }),
  );
  final message = await port.first;
  if (message is Result<ParsedDocument>) return message;
  // onError sends [error, stack trace] as strings; onExit sends null.
  final [error, stack] = message is List ? message : ['exited early', ''];
  throw RemoteError('$error', '$stack');
}

void _loadAndExit((SendPort, String, int) request) {
  final (reply, path, maxBytes) = request;
  Isolate.exit(reply, _load(path, maxBytes));
}

Result<ParsedDocument> _load(String path, int maxBytes) {
  try {
    final file = File(path);
    final size = file.lengthSync();
    if (size > maxBytes) {
      return Err(FileTooLarge(sizeBytes: size, limitBytes: maxBytes));
    }
    final bytes = file.readAsBytesSync();
    // The file can grow between the size check and the read.
    if (bytes.length > maxBytes) {
      return Err(FileTooLarge(sizeBytes: bytes.length, limitBytes: maxBytes));
    }
    return Ok(parseMarkdown(utf8.decode(bytes, allowMalformed: true)));
  } on FileSystemException {
    return const Err(FileUnreadable());
  }
}
