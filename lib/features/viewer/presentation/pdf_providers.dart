import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:mdviewer/core/menu_intents.dart';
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

/// One part of a page at full resolution: `region` is in fractions of the
/// page, and `width` is the width of the whole page in pixels.
typedef PdfDetailRequest = ({
  DocumentSource source,
  int page,
  int width,
  Rect region,
});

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

Duration? _noRetry(int retryCount, Object error) => null;

/// PNG bytes of one region of a page, rendered at full resolution.
///
/// Auto-disposed like [pdfPage]: a region that is no longer on screen
/// releases its bytes. Never retried: a failed sharp layer waits for the next
/// rest instead of queueing more renders on the native side.
@Riverpod(retry: _noRetry)
Future<Uint8List> pdfPageDetail(Ref ref, PdfDetailRequest request) async {
  final document = await ref.watch(pdfDocumentProvider(request.source).future);
  if (document case Ok(:final value)) {
    return await value.renderPage(
      request.page,
      width: request.width,
      region: request.region,
    );
  }
  throw StateError('The PDF is not open.');
}

/// How far the pages of one PDF are zoomed, as a multiple of fit-width.
///
/// The zoom is 1.25 to the power of a whole step count, so stepping back
/// always lands on exactly 1.0.
///
/// Auto-disposed with its viewer, so a reopened PDF starts at fit-width.
@riverpod
class PdfZoom extends _$PdfZoom {
  static const double minZoom = 0.5;
  static const double maxZoom = 3;
  static const double _factor = 1.25;

  /// 1.25^-3 = 0.512; one more step would be below [minZoom].
  static const int minStep = -3;

  /// 1.25^5 = 3.05, shown as [maxZoom].
  static const int maxStep = 5;

  int _step = 0;

  @override
  double build(DocumentSource source) {
    _step = 0;
    return 1;
  }

  /// Steps stop at the clamps: the step count stays in [minStep] to
  /// [maxStep], so the zoom stays in [minZoom] to [maxZoom].
  void apply(SizeStep step) {
    _step = switch (step) {
      SizeStep.larger => _step + 1,
      SizeStep.smaller => _step - 1,
      SizeStep.actual => 0,
    }.clamp(minStep, maxStep);
    state = math.pow(_factor, _step).toDouble().clamp(minZoom, maxZoom);
  }
}
