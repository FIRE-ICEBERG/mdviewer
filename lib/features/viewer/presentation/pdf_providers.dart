import 'dart:async';
import 'dart:typed_data';

import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'pdf_providers.g.dart';

/// Opens [source] on the native PDF renderer.
///
/// Auto-disposed: the native document is closed when its viewer closes.
@riverpod
Future<Result<PdfDocument>> pdfDocument(Ref ref, DocumentSource source) async {
  if (!isPdfDocumentName(source.name)) {
    return const Err(UnsupportedFileType());
  }
  final document = await openPdf(source.path);
  if (document case Ok(:final value)) {
    ref.onDispose(() => unawaited(value.close()));
  }
  return document;
}

/// One page to render: which document, which page, and how wide in pixels.
typedef PdfPageRequest = ({DocumentSource source, int page, int width});

/// PNG bytes of one rendered page.
///
/// Auto-disposed with no cache of its own: a page scrolled out of the lazy
/// list releases its bytes, and Flutter's `ImageCache` keeps recently decoded
/// frames for scroll-back.
@riverpod
Future<Uint8List> pdfPage(Ref ref, PdfPageRequest request) async {
  final document = await ref.watch(pdfDocumentProvider(request.source).future);
  if (document case Ok(:final value)) {
    return await value.renderPage(request.page, width: request.width);
  }
  throw StateError('The PDF is not open.');
}
