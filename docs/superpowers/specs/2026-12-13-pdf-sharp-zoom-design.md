# Sharp PDF pages when zoomed (macOS and iPadOS)

## Intent

On the Mac, pages of a PDF turn soft when the reader zooms with ⌘= (View >
Larger). The owner saw this and wants zoomed pages to be sharp.

**Why they blur today.** `_PageList` asks the native side for each page as one
bitmap, `zoomed width x device pixel ratio` pixels wide, capped at 2048 px
(`maxRenderWidth` in `pdf_viewer_screen.dart`, the same constant in
`PdfChannel.kt` and both `AppDelegate.swift` files). Past that cap the bitmap
is only stretched.

On a 2x display, a 1280 pt window is already past the cap at fit width (it
needs 2560 px). At the top zoom step (3.05x) the same window needs 7800 px.
Raising the cap is not an answer: one such page would be about 300 MB.

## Goals

- After scrolling or zooming stops, every page in view is sharp at the zoom
  in use, on macOS and iPadOS, for every zoom step (0.512x to 3.05x) and
  window size.
- Extra memory for sharpness stays around one screenful of pixels, however
  far the reader zooms.
- Scrolling stays as smooth as today. Sharpness may arrive a moment after
  the movement stops.

## Non-goals

- **Android.** This is deferred and stays exactly as today: phones rarely
  pass the cap.
- **Pinch zoom inside a page** (the per-page `InteractiveViewer`, up to 4x).
  It keeps stretching whatever is drawn, as today. It does get sharper at
  rest whenever the page under it is sharp.
- **Sharpness while still moving.** While scrolling, the reader sees the
  capped bitmap, as today.
- **Text selection or search in PDFs.** Still out of scope (CLAUDE.md).

## Anti-goals

These would make the change a failure even if pages end up sharp:

- Jank while scrolling, or a growing pile of renders queued behind a fast
  scroll.
- Memory that grows with the zoom level or with the document length.
- A flash or blank patch when the sharp layer arrives or goes away. The
  capped page must always be visible underneath.
- Weakening the native-channel rules: argument checks, the bitmap cap, and
  the serial queue.

## Approaches considered

- **A. Raise the cap.** One constant per platform. Rejected: 3x zoom on a
  Retina window needs pages of about 300 MB, and any cap that memory allows
  (around 4096 px) blurs again past about 1.6x.
- **B. At rest, re-render only the visible part of each page.** Chosen by
  the owner. When movement stops, each page in view asks for one extra
  bitmap covering only its visible region, at full device resolution, and
  shows it over the capped page.
  - Cost: one new native capability (render a region of a page) and one
    Dart layer.
  - Memory: about one screenful.
  - Trade-off: soft while moving, sharp about 0.2 s after stopping. Preview
    and browser PDF viewers behave the same way.
- **C. Tiles, as in a map app.** Sharp even while moving. Rejected for now:
  it needs a tile cache and many native calls, two to three times the work
  of B, for little gain when reading.

## Design

### Native: render a region (macOS and iOS)

- The existing `render` call takes optional arguments `left`, `top`,
  `right` and `bottom`.
  - They are fractions of the page as shown (rotation applied), measured
    from its top-left corner.
  - They must satisfy `0 <= left < right <= 1` and `0 <= top < bottom <= 1`,
    and all be finite. Otherwise the call fails with `bad arguments`.
  - With none of them present, behaviour is unchanged.
- With a region, `width` is the width of the **whole page** in pixels at the
  wanted resolution. The output bitmap covers only the region: it is about
  `(right-left) x width` by `(bottom-top) x pageHeightAtWidth` pixels.
- Separate caps for region renders, so a hostile request cannot allocate
  without bound:
  - the region bitmap is at most 4096 x 4096 = 16.8 million pixels, in any
    shape (a 5120 x 2880 region is not scaled);
  - the implied whole-page width is at most 16384 px.
  - When the bitmap would exceed the pixel count, both sides scale down by
    the same factor (still covering the same region) instead of failing.
    Dart drops the margin from the region first when the margined region
    would pass the cap.
- Same serial queue and same PNG output as today. The region is drawn by
  translating and scaling the CGContext before `page.draw(with: .mediaBox,
  to:)`, keeping the current rotation handling.
- Swift is shared in spirit only: macOS `PdfPlugin` and iOS `PdfPlugin` are
  separate files today and stay separate. The region math lives in a pure
  static function, `regionRenderSize(...)` or similar, that the tests can
  call directly.
- Android does not get these arguments. Dart never sends them there.

### Dart: sharp layer per page

- `PdfDocument.renderPage(page, width:, region:)` takes an optional region.
  The region is a `Rect` in fractions.
- A new provider family, `pdfPageDetail`, auto-disposed. Its key is
  `(source, page, width, region)`. It returns PNG bytes, on the same
  pattern as `pdfPage`.
- **When a page wants a sharp layer.** All of these hold:
  - the platform is macOS or iOS;
  - the wanted page width, `pagesWidth x dpr`, exceeds the width the capped
    page bitmap got;
  - the page is at least partly in view.
- **When it asks.** When movement has stopped:
  - both scroll positions are idle (vertical list and horizontal zoom
    scroller), the zoom is unchanged, and the layout size is unchanged;
  - then a short quiet period of about 200 ms has passed.
  - A new movement cancels the pending request. A result that arrives for a
    region no longer wanted is dropped by being auto-disposed.
- **Which region.**
  - The intersection of the page's rectangle with the list's viewport, in
    page fractions.
  - Expanded a little (about 10% of the viewport on each side) so small
    nudges keep it.
  - Snapped outward to a coarse grid (for example 1/32 of the page) so small
    scroll differences give the same key and reuse the result.
- **Showing it.**
  - A `Stack` inside the page's `InteractiveViewer` child: the capped page
    fills it, and the sharp layer is `Positioned` at the region's fractions
    and scaled to fit.
  - While a newer region loads, the previous sharp layer stays only if it
    was rendered for the same width. After a zoom change it is removed at
    once, because it would sit at the wrong scale.
  - No fade is needed. The layer replaces pixels of the same picture.
- **One render at a time.** At most one region render is in flight per
  document. Pages say what they want; a request that becomes obsolete
  before its turn never reaches the native side, and when the render in
  flight finishes the page that asked last goes next. A failed render is not
  retried; it waits for the next rest. A layer that already covers the
  visible part of its page, without the margin, is kept and nothing is
  asked.
- **Lifetime.** Leaving view disposes a page's layer with the page, as the
  lazy list already does. At most the pages in view hold one layer each.

### Constants and their sync

- The existing 2048 / 4096 whole-page caps are unchanged.
- The new region caps (4096 x 4096 region pixels, 16384 whole-page width) live in
  both Swift files and in `pdf_viewer_screen.dart`, each with a "keep in
  sync" comment, as the current caps have.

## Testing

- **Swift (macOS RunnerTests and iOS RunnerTests):**
  - region size math, including the scale-down past the pixel cap and rejection of
    bad fractions;
  - a pixel test: render a known page region and check that a mark at a
    known position lands where expected, including a rotated page.
- **Dart unit tests:**
  - region computation: viewport intersection, the margin, the grid snap,
    clamping to [0, 1];
  - the "wants a layer" rule.
- **Dart widget tests** (fake providers that record requests):
  - nothing is requested while moving;
  - one request per visible page after the quiet period;
  - no request when the page bitmap is already sharp;
  - no request on Android;
  - the layer is positioned at the region;
  - a zoom change drops the old layer.
- **Manual on a Mac:** ⌘= to 3x on a Retina display. Text is sharp after a
  stop; scrolling stays smooth; memory in Activity Monitor stays flat while
  paging through a long PDF zoomed in.

## Left to the builder

- The exact debounce, margin and grid values, within the ranges above.
- How to detect "idle":
  - for example `ScrollPosition.isScrollingNotifier` on both positions;
  - plus the zoom and the layout size from `_PageList`.
- How a page finds its rectangle in the viewport, for example its
  `RenderBox` compared with the list's.
