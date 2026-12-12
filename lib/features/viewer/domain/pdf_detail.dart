import 'dart:math' as math;
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:mdviewer/features/viewer/data/pdf_document.dart';

// The caps below are mirrored by the native renderers. Keep in sync with
// `macos/Runner/AppDelegate.swift` and `ios/Runner/AppDelegate.swift`; the
// whole-page caps also in `PdfChannel.kt` on Android.

/// Widest whole-page bitmap, in pixels. Keep in sync with
/// `macos/Runner/AppDelegate.swift`, `ios/Runner/AppDelegate.swift` and
/// `PdfChannel.kt`.
const int pdfMaxRenderWidth = 2048;

/// Tallest whole-page bitmap, in pixels. Keep in sync with
/// `macos/Runner/AppDelegate.swift`, `ios/Runner/AppDelegate.swift` and
/// `PdfChannel.kt`.
const int pdfMaxRenderHeight = 4096;

/// Most pixels one region bitmap may hold, in any shape (4096 x 4096). Keep
/// in sync with `macos/Runner/AppDelegate.swift` and
/// `ios/Runner/AppDelegate.swift`.
const int pdfMaxRegionPixels = 4096 * 4096;

/// Widest page a region is cut from, in pixels. Keep in sync with
/// `macos/Runner/AppDelegate.swift` and `ios/Runner/AppDelegate.swift`.
const int pdfMaxRegionPageWidth = 16384;

/// The width native actually renders a whole page at for a requested
/// [requested] width. Mirrors `renderSize` on the native side: capped at
/// [pdfMaxRenderWidth], then narrowed so the height stays within
/// [pdfMaxRenderHeight].
int pdfBaseRenderWidth(PdfPageSize size, int requested) {
  var w = requested.clamp(1, pdfMaxRenderWidth);
  final h = (w * size.height / size.width).ceil();
  if (h > pdfMaxRenderHeight) {
    w = math.max((w * pdfMaxRenderHeight / h).floor(), 1);
  }
  return w;
}

/// The page width, in device pixels, that a zoomed page wants. [pagesWidth]
/// is the on-screen width in logical pixels.
int pdfDetailPageWidth(double pagesWidth, double devicePixelRatio) =>
    (pagesWidth * devicePixelRatio).round().clamp(1, pdfMaxRegionPageWidth);

/// Whether a page needs a sharp layer on top of its whole-page bitmap.
///
/// Only macOS and iOS render regions, so only they want one, and only when
/// the zoomed width is wider than the whole-page bitmap already shows.
bool pdfWantsDetail({
  required TargetPlatform platform,
  required int wantedWidth,
  required int baseWidth,
}) {
  final regionPlatform =
      platform == TargetPlatform.macOS || platform == TargetPlatform.iOS;
  return regionPlatform && wantedWidth > baseWidth;
}

/// The part of [page] that a sharp layer should cover, as fractions of
/// [page], or null when [visible] does not reach [page].
///
/// [page] and [visible] share one coordinate space. [visible] is widened by
/// [margin] of its own width on each side and of its own height above and
/// below, so a small scroll does not expose a blurry edge. The result is
/// snapped outward to multiples of `1 / grid` so nearby scroll positions
/// ask for the same region.
Rect? pdfDetailRegion({
  required Rect page,
  required Rect visible,
  double margin = 0.1,
  int grid = 32,
}) {
  final dx = visible.width * margin;
  final dy = visible.height * margin;
  final clip = Rect.fromLTRB(
    visible.left - dx,
    visible.top - dy,
    visible.right + dx,
    visible.bottom + dy,
  ).intersect(page);
  if (clip.isEmpty) {
    return null;
  }
  double fraction(double value, double origin, double extent) =>
      ((value - origin) / extent).clamp(0.0, 1.0);
  double snapDown(double value) => (value * grid).floorToDouble() / grid;
  double snapUp(double value) => (value * grid).ceilToDouble() / grid;
  return Rect.fromLTRB(
    snapDown(fraction(clip.left, page.left, page.width)),
    snapDown(fraction(clip.top, page.top, page.height)),
    snapUp(fraction(clip.right, page.left, page.width)),
    snapUp(fraction(clip.bottom, page.top, page.height)),
  );
}

/// Like [pdfDetailRegion], but without the margin when the margined region,
/// rendered for a page [pageWidth] pixels wide, would hold more than
/// [pdfMaxRegionPixels] pixels. The native side would scale such a bitmap
/// down; the visible part is worth more than the margin.
Rect? pdfBoundedDetailRegion({
  required Rect page,
  required Rect visible,
  required int pageWidth,
}) {
  final margined = pdfDetailRegion(page: page, visible: visible);
  if (margined == null) {
    return null;
  }
  final scale = pageWidth / page.width;
  final pixels =
      margined.width *
      page.width *
      scale *
      margined.height *
      page.height *
      scale;
  if (pixels <= pdfMaxRegionPixels) {
    return margined;
  }
  return pdfDetailRegion(page: page, visible: visible, margin: 0);
}

/// Whether [shown] contains all of [needed]; both are fractions of a page.
bool pdfRegionCovers(Rect shown, Rect needed) =>
    shown.left <= needed.left &&
    shown.top <= needed.top &&
    shown.right >= needed.right &&
    shown.bottom >= needed.bottom;
