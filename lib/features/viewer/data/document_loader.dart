import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';

/// Largest file the viewer opens.
const int maxDocumentBytes = 10 * 1024 * 1024;

/// Extensions the document pipeline parses: Markdown and plain text, plus
/// HTML, which is converted into the same model.
const supportedDocumentExtensions = ['md', 'markdown', 'txt', 'html', 'htm'];

/// Everything the app can open: Markdown documents plus PDFs, which render
/// natively as page images instead of going through the parser.
const List<String> openableDocumentExtensions = [
  ...supportedDocumentExtensions,
  'pdf',
];

/// Whether [name] has one of the [supportedDocumentExtensions].
bool isSupportedDocumentName(String name) =>
    _hasExtension(name, supportedDocumentExtensions);

/// Whether [name] names a PDF.
bool isPdfDocumentName(String name) => _hasExtension(name, const ['pdf']);

/// Whether [name] names an HTML page.
bool isHtmlDocumentName(String name) =>
    _hasExtension(name, const ['html', 'htm']);

/// Whether [name] has one of the [openableDocumentExtensions].
bool isOpenableDocumentName(String name) =>
    _hasExtension(name, openableDocumentExtensions);

bool _hasExtension(String name, List<String> extensions) {
  final dot = name.lastIndexOf('.');
  return dot > 0 && extensions.contains(name.substring(dot + 1).toLowerCase());
}

/// Reads and parses the file at [path] on a background isolate: as HTML when
/// [html] is set, otherwise as Markdown. The caller decides from the file's
/// name, because stored copies do not keep their original extension.
///
/// Files larger than [maxBytes] are rejected before being read. Bytes that
/// are not valid UTF-8 become U+FFFD instead of failing.
///
/// When [cancel] completes first, the isolate is killed, so a hostile file
/// does not keep parsing after its viewer is gone, and the returned future
/// fails with a [StateError].
Future<Result<ParsedDocument>> loadDocument(
  String path, {
  bool html = false,
  int maxBytes = maxDocumentBytes,
  Future<void>? cancel,
}) async {
  final port = ReceivePort();
  final isolate = await Isolate.spawn(
    _loadAndExit,
    (port.sendPort, path, maxBytes, html),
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

void _loadAndExit((SendPort, String, int, bool) request) {
  final (reply, path, maxBytes, html) = request;
  Isolate.exit(reply, _load(path, maxBytes, html: html));
}

Result<ParsedDocument> _load(String path, int maxBytes, {required bool html}) {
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
    final text = utf8.decode(bytes, allowMalformed: true);
    return Ok(html ? parseHtml(text) : parseMarkdown(text));
  } on FileSystemException {
    return const Err(FileUnreadable());
  }
}
