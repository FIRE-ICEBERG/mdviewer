import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

part 'viewer_providers.g.dart';

/// Loads and parses [source] off the main isolate.
///
/// Auto-disposed: the parsed document is released when its viewer closes.
@riverpod
Future<Result<ParsedDocument>> document(Ref ref, DocumentSource source) {
  if (!isSupportedDocumentName(source.name)) {
    return Future.value(const Err(UnsupportedFileType()));
  }
  return loadDocument(source.path);
}

typedef LinkOpener = Future<bool> Function(Uri uri);

/// Opens an already validated link outside the app.
@riverpod
LinkOpener linkOpener(Ref ref) =>
    (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
