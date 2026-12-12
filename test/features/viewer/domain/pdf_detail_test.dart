import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/features/viewer/domain/pdf_detail.dart';

void main() {
  test('base width is capped at 2048', () {
    expect(pdfBaseRenderWidth((width: 612, height: 792), 5000), 2048);
  });

  test('a tall page gets narrower to stay under 4096 high', () {
    expect(pdfBaseRenderWidth((width: 100, height: 1000), 2048), 409);
  });

  test('an absurdly tall page still gets 1 px', () {
    expect(pdfBaseRenderWidth((width: 1, height: 100000), 2048), 1);
  });

  test('detail width is the zoomed width in pixels, capped at 16384', () {
    expect(pdfDetailPageWidth(1000, 2), 2000);
    expect(pdfDetailPageWidth(9000, 2), 16384);
  });

  test('only macOS and iOS want a layer, and only past the base width', () {
    expect(
      pdfWantsDetail(
        platform: TargetPlatform.macOS,
        wantedWidth: 2400,
        baseWidth: 2048,
      ),
      isTrue,
    );
    expect(
      pdfWantsDetail(
        platform: TargetPlatform.iOS,
        wantedWidth: 2400,
        baseWidth: 2048,
      ),
      isTrue,
    );
    expect(
      pdfWantsDetail(
        platform: TargetPlatform.macOS,
        wantedWidth: 2048,
        baseWidth: 2048,
      ),
      isFalse,
    );
    expect(
      pdfWantsDetail(
        platform: TargetPlatform.android,
        wantedWidth: 4000,
        baseWidth: 2048,
      ),
      isFalse,
    );
  });

  test('the region is the visible part, snapped outward to 1/32', () {
    expect(
      pdfDetailRegion(
        page: const Rect.fromLTRB(0, 0, 1000, 2000),
        visible: const Rect.fromLTRB(0, 500, 1000, 1100),
        margin: 0,
      ),
      const Rect.fromLTRB(0, 0.25, 1, 0.5625),
    );
  });

  test('the margin widens the region', () {
    expect(
      pdfDetailRegion(
        page: const Rect.fromLTRB(0, 0, 1000, 2000),
        visible: const Rect.fromLTRB(0, 500, 1000, 1100),
      ),
      const Rect.fromLTRB(0, 0.21875, 1, 0.59375),
    );
  });

  test('a page out of view, margin included, has no region', () {
    expect(
      pdfDetailRegion(
        page: const Rect.fromLTRB(0, 3000, 1000, 5000),
        visible: const Rect.fromLTRB(0, 0, 1000, 600),
      ),
      isNull,
    );
  });

  test('a page scrolled sideways stops at the visible edge', () {
    expect(
      pdfDetailRegion(
        page: const Rect.fromLTRB(-500, 0, 1500, 1000),
        visible: const Rect.fromLTRB(0, 0, 800, 600),
        margin: 0,
      ),
      const Rect.fromLTRB(0.25, 0, 0.65625, 0.625),
    );
  });
}
