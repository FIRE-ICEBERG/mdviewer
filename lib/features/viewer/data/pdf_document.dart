import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:mdviewer/core/result.dart';

/// Channel to the native PDF renderer: `PdfChannel.kt` on Android and
/// `PdfPlugin` in `AppDelegate.swift` on iOS and macOS.
///
/// Dart never parses PDF bytes. The native side opens the file with the
/// renderer the OS ships (PdfRenderer / PDFKit) and rasterizes one page per
/// call, on its own serial queue so a close can never race a render.
const String pdfChannelName = 'xyz.agle.mdviewer/pdf';
const MethodChannel _methods = MethodChannel(pdfChannelName);

/// Size of one page in PDF points.
typedef PdfPageSize = ({double width, double height});

/// Opens the PDF at [path] on the native side.
Future<Result<PdfDocument>> openPdf(String path) async {
  try {
    final payload = await _methods.invokeMethod<Object?>('open', {
      'path': path,
    });
    return parsePdfOpenResult(payload);
  } on PlatformException {
    return const Err(FileUnreadable());
  }
}

/// Decodes what the native side sends for an opened PDF.
///
/// - `{id, pageSizes}`: open. `pageSizes` holds (width, height) pairs in
///   points, one pair per page, so every page has its aspect ratio before
///   anything is rendered.
/// - `{error: 'protected'}`: password-protected.
///
/// Anything else, including a document with no pages or a page with no area,
/// is unreadable.
Result<PdfDocument> parsePdfOpenResult(Object? payload) {
  switch (payload) {
    case {'id': final int id, 'pageSizes': final Float64List sizes}
        when sizes.isNotEmpty && sizes.length.isEven:
      final pages = <PdfPageSize>[];
      for (var i = 0; i < sizes.length; i += 2) {
        final width = sizes[i];
        final height = sizes[i + 1];
        if (width.isNaN || height.isNaN || width <= 0 || height <= 0) {
          return const Err(FileUnreadable());
        }
        pages.add((width: width, height: height));
      }
      return Ok(PdfDocument(id: id, pageSizes: pages));
    case {'error': 'protected'}:
      return const Err(FileProtected());
    default:
      return const Err(FileUnreadable());
  }
}

/// One PDF document held open by the native side, named by [id] there.
final class PdfDocument {
  new({required this.id, required this.pageSizes});

  final int id;
  final List<PdfPageSize> pageSizes;

  int get pageCount => pageSizes.length;

  /// Renders page [page] (0-based) as a PNG no wider than [width] pixels.
  ///
  /// With a [region], only that part of the page is rendered, and [width] is
  /// still the width of the whole page. [region] is in fractions of the page
  /// as shown, measured from its top-left corner.
  Future<Uint8List> renderPage(
    int page, {
    required int width,
    Rect? region,
  }) async {
    final bytes = await _methods.invokeMethod<Uint8List>('render', {
      'id': id,
      'page': page,
      'width': width,
      if (region != null) ...{
        'left': region.left,
        'top': region.top,
        'right': region.right,
        'bottom': region.bottom,
      },
    });
    if (bytes == null) {
      throw PlatformException(code: 'render', message: 'no image');
    }
    return bytes;
  }

  /// Frees the native document. Safe to call for one that is already gone.
  Future<void> close() async {
    try {
      await _methods.invokeMethod<void>('close', {'id': id});
    } on PlatformException {
      // Already closed, or the engine is going away; nothing left to free.
    }
  }
}
