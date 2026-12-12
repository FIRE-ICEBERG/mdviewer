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

  group('region size cap', () {
    const page = Rect.fromLTRB(0, 0, 1000, 2000);
    const visible = Rect.fromLTRB(0, 500, 1000, 1100);

    test('keeps the margin while the bitmap stays within the cap', () {
      // 1000 px wide page: region 1 x 0.375 of it is 1000 x 750 pixels.
      expect(
        pdfBoundedDetailRegion(page: page, visible: visible, pageWidth: 1000),
        const Rect.fromLTRB(0, 0.21875, 1, 0.59375),
      );
    });

    test('drops the margin when the margined bitmap passes the cap', () {
      // 10000 px wide page, 20000 high: the margined region is 10000 x 7500 =
      // 75 million pixels, over 16.8 million. Without the margin (0.25 to
      // 0.5625 of the height) it is the plain visible region.
      expect(
        pdfBoundedDetailRegion(page: page, visible: visible, pageWidth: 10000),
        const Rect.fromLTRB(0, 0.25, 1, 0.5625),
      );
    });

    test('the cap itself still keeps the margin', () {
      // 4096 x 4096 page: margined region 1 x 0.375 would be 4096 x 1536,
      // far under; check the exact boundary with a square region instead.
      const square = Rect.fromLTRB(0, 0, 4096, 4096);
      expect(
        pdfBoundedDetailRegion(page: square, visible: square, pageWidth: 4096),
        const Rect.fromLTRB(0, 0, 1, 1),
      );
    });

    test('a page out of view has no region', () {
      expect(
        pdfBoundedDetailRegion(
          page: const Rect.fromLTRB(0, 3000, 1000, 5000),
          visible: const Rect.fromLTRB(0, 0, 1000, 600),
          pageWidth: 1000,
        ),
        isNull,
      );
    });
  });

  group('region cover', () {
    const shown = Rect.fromLTRB(0, 0.25, 1, 0.75);

    test('a region inside the shown one is covered', () {
      expect(
        pdfRegionCovers(shown, const Rect.fromLTRB(0.1, 0.3, 0.9, 0.7)),
        isTrue,
      );
      expect(pdfRegionCovers(shown, shown), isTrue);
    });

    test('a region reaching outside the shown one is not covered', () {
      expect(
        pdfRegionCovers(shown, const Rect.fromLTRB(0, 0.2, 1, 0.7)),
        isFalse,
      );
      expect(
        pdfRegionCovers(shown, const Rect.fromLTRB(0, 0.3, 1, 0.8)),
        isFalse,
      );
    });
  });
}
