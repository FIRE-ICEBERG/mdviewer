# Sharp PDF Pages When Zoomed: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** On macOS and iPadOS, every PDF page in view becomes sharp shortly after scrolling or zooming stops, at any zoom step and window size.

**Architecture:**
- The native `render` call learns to draw only a region of a page.
- Dart adds a provider for those region renders and pure helpers that decide when a page needs one and which region.
- A rest signal fires about 200 ms after the last scroll, zoom or resize.
- Each page item then asks for its visible region and lays the result over the capped page bitmap.
- Android is untouched.

**Tech Stack:**
- Flutter 3.50 / Dart 3.14
- Riverpod codegen
- Swift + PDFKit (macOS `NSBitmapImageRep`, iOS `UIGraphicsImageRenderer`)
- Swift Testing

**Spec:** `docs/superpowers/specs/2026-12-13-pdf-sharp-zoom-design.md`

## Global Constraints

- Follow CLAUDE.md:
  - import `package:material_ui/material_ui.dart`, never `flutter/material.dart`;
  - `const new(...)` constructors;
  - no `dynamic`;
  - Riverpod via `@riverpod` codegen, with `*.g.dart` committed;
  - dispose every controller, listener and timer.
- Whole-page caps stay **2048 px wide and 4096 px tall**, unchanged on every platform.
- Region-render caps:
  - **4096 x 4096 = 16.8 million pixels** in the region bitmap, in any shape;
  - **16384 px** for the implied whole-page width.
  - A region bitmap that would pass the pixel count is scaled down to fit, not refused; Dart drops the margin first when it would pass the cap.
- Every cap constant carries a "Keep in sync with ..." comment naming the other copies:
  - `macos/Runner/AppDelegate.swift`
  - `ios/Runner/AppDelegate.swift`
  - `lib/features/viewer/domain/pdf_detail.dart`
- Channel arguments for a region:
  - the doubles `left`, `top`, `right` and `bottom`, as fractions of the page as shown (rotation applied), from its top-left;
  - valid only when all four are present, all finite, `0 <= left < right <= 1` and `0 <= top < bottom <= 1`;
  - anything else (some present, NaN, inverted, out of range) fails with `FlutterError(code: "render", message: "bad arguments")`;
  - with none present, `render` behaves exactly as today.
- With a region, `width` means the width in pixels of the **whole page** at the wanted resolution.
- Region renders run on the existing serial `queue` and return PNG bytes, like whole-page renders.
- No file under `android/` changes. Dart sends region arguments only when `defaultTargetPlatform` is `macOS` or `iOS`.
- Values:
  - quiet period **200 ms**;
  - region margin **10%** of the visible rect's width and height on each side;
  - region grid **1/32** of the page.
- Out of scope:
  - pinch zoom inside a page (`InteractiveViewer`) stays as it is;
  - nothing gets sharper while still moving.
- Before every commit: `dart format .`, `flutter analyze` (0 issues) and `flutter test` (all pass).
- Swift tests:
  - macOS: `flutter build macos --debug && xcodebuild test -workspace macos/Runner.xcworkspace -scheme Runner -destination 'platform=macOS'`
  - iOS: `flutter build ios --simulator --debug && xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner -destination 'id=CB08E12F-9CAA-481A-A991-F94B8C04FDEF'`. If that simulator is gone, pick an iPhone or iPad simulator from `xcodebuild -showdestinations -workspace ios/Runner.xcworkspace -scheme Runner`.
- Commit messages are English conventional commits, ending with the attribution trailer the session gives.

## Review Focus

1. **Rotated pages (90°/270°).** The region must land on the same part of the page the reader sees. Covered by the rotated-region pixel tests in Tasks 1 and 2.
2. **Very tall or narrow pages.** Native shrinks their whole-page width below 2048 to respect the 4096 height cap, so "already sharp" must be judged against that real width. Covered by the `pdfBaseRenderWidth` tests in Task 4.
3. **A zoomed page scrolled sideways.** The region must stop at the horizontal scroller's edge, not the page's. Covered by the horizontal-clip test of `pdfDetailRegion` in Task 4.
4. **Several ⌘= presses inside one quiet period.** Only the final width is requested, and the old layer is gone at once. Covered by the zoom test in Task 5.
5. **Leaving the viewer during the quiet period or an in-flight render.** No request, no `setState` after dispose, no exception. Covered by the dispose test in Task 5.

---

### Task 1: macOS: render a region of a page

**Files:**
- Modify: `macos/Runner/AppDelegate.swift` (`PdfPlugin`)
- Test: `macos/RunnerTests/RunnerTests.swift`

**Interfaces:**
- Produces (static, on `PdfPlugin`, `internal` for `@testable import Folio`):
  - `enum RegionArgument: Equatable { case none, region(CGRect), invalid }`. The `CGRect` is in fractions: `x` = left, `y` = top, `width` = right - left, `height` = bottom - top.
  - `static func parseRegion(_ arguments: [String: Any]?) -> RegionArgument`
  - `static let maxRegionSide: CGFloat = 4096`
  - `static let maxRegionPageWidth = 16384`
  - `static func regionRenderSize(pageSize: CGSize, pageWidth: Int, region: CGRect) -> CGSize?`. Returns the bitmap size in pixels, or nil for an empty page. `pageWidth` is clamped to `1...maxRegionPageWidth`; the scale is `pageWidth / pageSize.width` pixels per point; each side is rounded up; if either side passes `maxRegionSide`, both scale down by the same factor so the larger is exactly `maxRegionSide`; at least 1x1.
  - `static func renderRegionPNG(page: PDFPage, pageWidth: Int, region: CGRect) -> Data?`
- `handle` (`"render"`):
  - `.invalid` → `bad arguments`;
  - `.region(r)` → `renderRegionPNG`;
  - `.none` → the existing path.

- [ ] **Step 1: Write the failing tests.** Use the existing `makePage()`: a 200x100 pt page with a red 20x20 pt square in the top-left as shown.

```swift
@Test func testParseRegionNoneWhenAbsent() {
  #expect(PdfPlugin.parseRegion(["id": 1, "page": 0, "width": 10]) == .none)
}
@Test func testParseRegionValid() {
  #expect(PdfPlugin.parseRegion(["left": 0.25, "top": 0.5, "right": 0.75, "bottom": 1.0])
    == .region(CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.5)))
}
@Test(arguments: [
  ["left": 0.25, "top": 0.5, "right": 0.75] as [String: Any],          // one missing
  ["left": 0.5, "top": 0.0, "right": 0.5, "bottom": 1.0],              // empty width
  ["left": 0.0, "top": 0.6, "right": 1.0, "bottom": 0.4],              // inverted
  ["left": -0.1, "top": 0.0, "right": 1.0, "bottom": 1.0],             // below 0
  ["left": 0.0, "top": 0.0, "right": 1.1, "bottom": 1.0],              // above 1
  ["left": Double.nan, "top": 0.0, "right": 1.0, "bottom": 1.0],       // not finite
  ["left": "0", "top": 0.0, "right": 1.0, "bottom": 1.0],              // not a number
])
func testParseRegionInvalid(arguments: [String: Any]) {
  #expect(PdfPlugin.parseRegion(arguments) == .invalid)
}
@Test func testRegionRenderSizeScalesTheRegion() {
  // 4 px per point; the region is 500 x 250 pt.
  #expect(PdfPlugin.regionRenderSize(pageSize: CGSize(width: 1000, height: 2000), pageWidth: 4000,
    region: CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.125)) == CGSize(width: 2000, height: 1000))
}
@Test func testRegionRenderSizeScalesDownPastTheSideCap() {
  #expect(PdfPlugin.regionRenderSize(pageSize: CGSize(width: 1000, height: 1000), pageWidth: 16384,
    region: CGRect(x: 0, y: 0, width: 1, height: 1)) == CGSize(width: 4096, height: 4096))
}
@Test func testRegionRenderSizeClampsThePageWidth() {
  #expect(PdfPlugin.regionRenderSize(pageSize: CGSize(width: 1000, height: 1000), pageWidth: 100_000,
    region: CGRect(x: 0, y: 0, width: 0.1, height: 0.1)) == CGSize(width: 1639, height: 1639))
}
@Test func testRegionRenderSizeRejectsEmptyPage() {
  #expect(PdfPlugin.regionRenderSize(pageSize: CGSize(width: 0, height: 100), pageWidth: 800,
    region: CGRect(x: 0, y: 0, width: 1, height: 1)) == nil)
}
@Test func testRenderRegionPNGShowsTheTopLeftQuarter() throws {
  // 800 px wide page = 4 px/pt; the top-left quarter is 100 x 50 pt = 400 x 200 px.
  let bitmap = try Self.decode(PdfPlugin.renderRegionPNG(page: try Self.makePage(), pageWidth: 800,
    region: CGRect(x: 0, y: 0, width: 0.5, height: 0.5)))
  #expect(bitmap.pixelsWide == 400 && bitmap.pixelsHigh == 200)
  #expect(Self.isRed(bitmap.colorAt(x: 5, y: 5)))
  #expect(Self.isRed(bitmap.colorAt(x: 75, y: 75)))
  #expect(Self.isWhite(bitmap.colorAt(x: 85, y: 85)))
  #expect(Self.isWhite(bitmap.colorAt(x: 395, y: 195)))
}
@Test func testRenderRegionPNGLeavesOutWhatIsOutside() throws {
  let bitmap = try Self.decode(PdfPlugin.renderRegionPNG(page: try Self.makePage(), pageWidth: 800,
    region: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)))
  #expect(Self.isWhite(bitmap.colorAt(x: 5, y: 5)))
}
@Test func testRenderRegionPNGHonoursPageRotation() throws {
  let page = try Self.makePage()
  page.rotation = 90
  // Shown as 100 x 200 pt with the red square top-right (x 80-100, y 0-20 pt).
  // Region: x 50-100 pt, y 0-50 pt, at 4 px/pt = 200 x 200 px; red at x 120-200, y 0-80.
  let bitmap = try Self.decode(PdfPlugin.renderRegionPNG(page: page, pageWidth: 400,
    region: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.25)))
  #expect(bitmap.pixelsWide == 200 && bitmap.pixelsHigh == 200)
  #expect(Self.isRed(bitmap.colorAt(x: 195, y: 5)))
  #expect(Self.isWhite(bitmap.colorAt(x: 5, y: 5)))
  #expect(Self.isWhite(bitmap.colorAt(x: 195, y: 195)))
}
```

- [ ] **Step 2: Run the macOS Swift tests (command in Global Constraints).** Expected: they fail to compile because `parseRegion`, `regionRenderSize` and `renderRegionPNG` do not exist.

- [ ] **Step 3: Implement.**
  - `renderRegionPNG` reuses `displaySize(of:)` and the `NSBitmapImageRep` setup of `renderPNG`, with the bitmap size from `regionRenderSize`.
  - Before `page.draw(with: .mediaBox, to:)`, it maps the region to the bitmap. The context is bottom-left origin, so with display size `W x H` and region `r`:
    - `scaleBy(x: size.width / (r.width * W), y: size.height / (r.height * H))`
    - then `translateBy(x: -r.minX * W, y: -(1 - r.maxY) * H)`
  - Keep the comment about not applying `transform(for:)`.
  - Wire `parseRegion` into `handle` before `queue.async`.

- [ ] **Step 4: Run the macOS Swift tests.** Expected: all pass, the old ones included.

- [ ] **Step 5: Commit.** `feat(macos): render a region of a PDF page at full resolution`

### Task 2: iOS: render a region of a page

**Files:**
- Modify: `ios/Runner/AppDelegate.swift` (`PdfPlugin`)
- Test: `ios/RunnerTests/RunnerTests.swift`

**Interfaces:**
- Produces the same static API as Task 1, on the iOS `PdfPlugin`, for `@testable import Runner`:
  - `RegionArgument`, `parseRegion`, `maxRegionSide`, `maxRegionPageWidth`, `regionRenderSize` and `renderRegionPNG`, with identical semantics.
- The iOS whole-page path, `thumbnail(of:for:)`, stays as it is.

- [ ] **Step 1: Write the failing tests.**
  - Port every Task 1 test to `ios/RunnerTests/RunnerTests.swift`, with the same names and values.
  - Add a `makePage()` helper there that builds the same 200x100 pt PDF with the red 20x20 square in the top-left. It uses `CGContext(consumer:mediaBox:)`, as on macOS, and `CGColor` from `UIColor`.
  - Decode with `UIImage(data:)` and read pixels through a `CGContext` you draw it into; write a small `pixel(x:y:)` helper.

- [ ] **Step 2: Run the iOS Swift tests (command in Global Constraints).** Expected: compile failure for the missing API.

- [ ] **Step 3: Implement.**
  - `renderRegionPNG` uses `UIGraphicsImageRenderer` with `scale = 1` and `opaque = true`, fills white, then draws through `context.cgContext`.
  - The UIKit context is top-left origin, so first flip: `translateBy(x: 0, y: size.height)` and `scaleBy(x: 1, y: -1)`.
  - Then apply exactly the macOS scale and translate, and call `page.draw(with: .mediaBox, to:)`.
  - Wire `parseRegion` into `handle` as on macOS.

- [ ] **Step 4: Run the iOS Swift tests.** Expected: all pass, the 4 existing ones included.

- [ ] **Step 5: Commit.** `feat(ios): render a region of a PDF page at full resolution`

### Task 3: Dart: ask for a region over the channel

**Files:**
- Modify: `lib/features/viewer/data/pdf_document.dart`
- Modify: `lib/features/viewer/presentation/pdf_providers.dart` (+ regenerated `pdf_providers.g.dart`)
- Test: `test/features/viewer/data/pdf_document_test.dart`
- Test: `test/features/viewer/presentation/pdf_providers_test.dart`

**Interfaces:**
- Consumes: the channel arguments from Tasks 1 and 2.
- Produces:
  - `Future<Uint8List> PdfDocument.renderPage(int page, {required int width, Rect? region})`. It sends `left`, `top`, `right` and `bottom` (doubles) only when `region` is non-null. `Rect` comes from `dart:ui`.
  - `typedef PdfDetailRequest = ({DocumentSource source, int page, int width, Rect region});`
  - `@riverpod Future<Uint8List> pdfPageDetail(Ref ref, PdfDetailRequest request)`. It is auto-disposed, follows the same pattern as `pdfPage`, and calls `renderPage(request.page, width: request.width, region: request.region)`.

- [ ] **Step 1: Write the failing tests.**

```dart
test('renderPage sends a region as page fractions', () async {
  mock((call) => call.method == 'render' ? Uint8List.fromList([1]) : null);
  final document = PdfDocument(id: 3, pageSizes: const [(width: 612.0, height: 792.0)]);

  await document.renderPage(0, width: 4000, region: const Rect.fromLTRB(0.25, 0.5, 0.75, 1));

  expect(calls.single.arguments, {
    'id': 3, 'page': 0, 'width': 4000,
    'left': 0.25, 'top': 0.5, 'right': 0.75, 'bottom': 1.0,
  });
});
```

  The existing test `renderPage asks for the page at the given width` must keep passing unchanged. It shows that no region means no region keys.

  In `pdf_providers_test.dart`:

```dart
test('pdfPageDetail renders the region through the open document', () async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  const region = Rect.fromLTRB(0, 0, 0.5, 0.5);

  await container
      .listen(pdfPageDetailProvider((source: source, page: 0, width: 4000, region: region)).future, (_, _) {})
      .read();

  expect(calls.map((call) => call.method), ['open', 'render']);
  expect((calls.last.arguments as Map<Object?, Object?>)['right'], 0.5);
});
```

- [ ] **Step 2: Run** `flutter test test/features/viewer/data/pdf_document_test.dart test/features/viewer/presentation/pdf_providers_test.dart`. Expected: compile errors, because `region:` and `pdfPageDetailProvider` are missing.

- [ ] **Step 3: Implement**, then run `dart run build_runner build --delete-conflicting-outputs`.

- [ ] **Step 4: Run the same tests.** Expected: pass. Then `flutter analyze` and `flutter test`.

- [ ] **Step 5: Commit.** `feat(viewer): ask the native side for a region of a PDF page`

### Task 4: Dart: decide when and where a page needs a sharp layer

**Files:**
- Create: `lib/features/viewer/domain/pdf_detail.dart`
- Create: `lib/features/viewer/presentation/pdf_rest_signal.dart`
- Modify: `lib/features/viewer/presentation/pdf_viewer_screen.dart`. Only `_PageList.maxRenderWidth` changes, to `pdfMaxRenderWidth`.
- Test: `test/features/viewer/domain/pdf_detail_test.dart`
- Test: `test/features/viewer/presentation/pdf_rest_signal_test.dart`

**Interfaces:**
- Produces, in `pdf_detail.dart` (pure, no widgets; `Rect` and `TargetPlatform` only):
  - `const int pdfMaxRenderWidth = 2048;`
  - `const int pdfMaxRenderHeight = 4096;`
  - `const int pdfMaxRegionSide = 4096;`
  - `const int pdfMaxRegionPageWidth = 16384;`
  - each with a "Keep in sync" comment.
  - `int pdfBaseRenderWidth(PdfPageSize size, int requested)`: the width native actually renders a whole page at. It mirrors `renderSize`:
    - `w = requested.clamp(1, pdfMaxRenderWidth)`;
    - `h = (w * size.height / size.width).ceil()`;
    - if `h > pdfMaxRenderHeight`, then `w = max((w * pdfMaxRenderHeight / h).floor(), 1)`.
  - `int pdfDetailPageWidth(double pagesWidth, double devicePixelRatio)`: `(pagesWidth * devicePixelRatio).round().clamp(1, pdfMaxRegionPageWidth)`.
  - `bool pdfWantsDetail({required TargetPlatform platform, required int wantedWidth, required int baseWidth})`: true only for `macOS` or `iOS` with `wantedWidth > baseWidth`.
  - `Rect? pdfDetailRegion({required Rect page, required Rect visible, double margin = 0.1, int grid = 32})`:
    - `page` and `visible` are in the same coordinates;
    - expand `visible` by `margin x its width` left and right and `margin x its height` above and below;
    - intersect it with `page`; return null if the result has no area;
    - convert to fractions of `page`;
    - snap outward to the grid: floor left and top, ceil right and bottom, to multiples of `1/grid`;
    - clamp to `[0, 1]`.
- Produces, in `pdf_rest_signal.dart`:
  - `class PdfRestSignal extends ChangeNotifier`
  - `static const Duration quiet = Duration(milliseconds: 200);`
  - `bool get atRest`
  - `void moved()`
  - `dispose()` cancels its timer.
  - Behaviour:
    - It starts not at rest, with the quiet timer already running, so a freshly opened PDF gets its first rest.
    - `moved()` sets not-at-rest (notifying only if it was at rest) and restarts the timer.
    - When the timer fires, it sets at rest and notifies.

- [ ] **Step 1: Write the failing tests.**

```dart
// pdf_detail_test.dart
test('base width is capped at 2048', () =>
    expect(pdfBaseRenderWidth((width: 612, height: 792), 5000), 2048));
test('a tall page gets narrower to stay under 4096 high', () =>
    expect(pdfBaseRenderWidth((width: 100, height: 1000), 2048), 409));
test('an absurdly tall page still gets 1 px', () =>
    expect(pdfBaseRenderWidth((width: 1, height: 100000), 2048), 1));
test('detail width is the zoomed width in pixels, capped at 16384', () {
  expect(pdfDetailPageWidth(1000, 2), 2000);
  expect(pdfDetailPageWidth(9000, 2), 16384);
});
test('only macOS and iOS want a layer, and only past the base width', () {
  expect(pdfWantsDetail(platform: TargetPlatform.macOS, wantedWidth: 2400, baseWidth: 2048), isTrue);
  expect(pdfWantsDetail(platform: TargetPlatform.iOS, wantedWidth: 2400, baseWidth: 2048), isTrue);
  expect(pdfWantsDetail(platform: TargetPlatform.macOS, wantedWidth: 2048, baseWidth: 2048), isFalse);
  expect(pdfWantsDetail(platform: TargetPlatform.android, wantedWidth: 4000, baseWidth: 2048), isFalse);
});
test('the region is the visible part, snapped outward to 1/32', () => expect(
    pdfDetailRegion(page: const Rect.fromLTRB(0, 0, 1000, 2000),
        visible: const Rect.fromLTRB(0, 500, 1000, 1100), margin: 0),
    const Rect.fromLTRB(0, 0.25, 1, 0.5625)));
test('the margin widens the region', () => expect(
    pdfDetailRegion(page: const Rect.fromLTRB(0, 0, 1000, 2000),
        visible: const Rect.fromLTRB(0, 500, 1000, 1100)),
    const Rect.fromLTRB(0, 0.21875, 1, 0.59375)));
test('a page out of view, margin included, has no region', () => expect(
    pdfDetailRegion(page: const Rect.fromLTRB(0, 3000, 1000, 5000),
        visible: const Rect.fromLTRB(0, 0, 1000, 600)),
    isNull));
test('a page scrolled sideways stops at the visible edge', () => expect(
    pdfDetailRegion(page: const Rect.fromLTRB(-500, 0, 1500, 1000),
        visible: const Rect.fromLTRB(0, 0, 800, 600), margin: 0),
    const Rect.fromLTRB(0.25, 0, 0.65625, 0.625)));
```

```dart
// pdf_rest_signal_test.dart (fakeAsync from package:fake_async, or testWidgets + tester.pump)
test('comes to rest one quiet period after it is made', () => fakeAsync((async) {
  final signal = PdfRestSignal(); addTearDown(signal.dispose);
  expect(signal.atRest, isFalse);
  async.elapse(PdfRestSignal.quiet);
  expect(signal.atRest, isTrue);
}));
test('movement restarts the quiet period', () => fakeAsync((async) {
  final signal = PdfRestSignal(); addTearDown(signal.dispose);
  var notified = 0; signal.addListener(() => notified++);
  async.elapse(PdfRestSignal.quiet);          // at rest: 1
  signal.moved();                              // leaves rest: 2
  async.elapse(const Duration(milliseconds: 150));
  signal.moved();                              // still moving: no notification
  async.elapse(const Duration(milliseconds: 150));
  expect(signal.atRest, isFalse);
  async.elapse(const Duration(milliseconds: 50));
  expect(signal.atRest, isTrue);               // at rest again: 3
  expect(notified, 3);
}));
test('dispose stops the timer', () => fakeAsync((async) {
  PdfRestSignal().dispose();
  async.elapse(PdfRestSignal.quiet);           // would throw if it notified after dispose
}));
```

  If `fake_async` is not already a dev dependency, use `testWidgets` with `tester.pump(duration)` instead. Do not add a dependency.

- [ ] **Step 2: Run both test files.** Expected: compile errors.

- [ ] **Step 3: Implement both files.** Point `_PageList.maxRenderWidth` at `pdfMaxRenderWidth`.

- [ ] **Step 4: Run both test files, then `flutter analyze` and `flutter test`.** Expected: all pass.

- [ ] **Step 5: Commit.** `feat(viewer): decide when and where a PDF page needs a sharp layer`

### Task 5: Dart: lay the sharp layer over each page in view

**Files:**
- Modify: `lib/features/viewer/presentation/pdf_viewer_screen.dart`
- Modify: `CLAUDE.md`. In the PDF sentence near the top, add: "On iOS and macOS a zoomed page also gets a sharp render of only its visible region (`pdf_detail.dart`)."
- Test: `test/features/viewer/presentation/pdf_viewer_screen_test.dart`

**Interfaces:**
- Consumes:
  - `pdfPageDetailProvider` and `PdfDetailRequest` (Task 3);
  - everything in `pdf_detail.dart` and `PdfRestSignal` (Task 4).
- Wiring (the shape is decided; the code is the builder's):
  - `_PdfViewerScreenState` owns a `PdfRestSignal` and disposes it.
  - It calls `moved()` from a `NotificationListener<ScrollNotification>` around the page list, on `ScrollStartNotification` and `ScrollUpdateNotification` from either scroller, and from `_zoom`.
  - `_PageList` calls `moved()` (post-frame) when its layout constraints change.
  - `_PageList` passes the signal and the wanted detail width, `pdfDetailPageWidth(pagesWidth, dpr)`, to each `_PageItem`.
- `_PageItem` becomes stateful. When the signal comes to rest and the page wants a layer (`pdfWantsDetail` with `pdfBaseRenderWidth(size, request.width)`), it computes the region after the frame:
  - `page` is the global rect of the page's `AspectRatio` box;
  - `visible` is the intersection of the global rects of every ancestor `Scrollable`: walk `Scrollable.maybeOf` upwards; there are two, the list and the horizontal scroller.
- It requests `pdfPageDetailProvider((source, page, width: detailWidth, region))`.
- The layer:
  - goes inside the `InteractiveViewer` child: `Stack(fit: StackFit.expand)` with the page image, then `Positioned.fromRect` at `region x page size`;
  - is an `Image.memory(fit: BoxFit.fill, gaplessPlayback: true)` with key `Key('pdf-detail')`.
- While a newer region loads, the last loaded layer stays shown only if its width equals the current detail width. Otherwise no layer is shown.
- No timer, listener or provider subscription outlives the item.
- Replace the `ponytail` blur comment on `_PageItem` with one line saying where sharpness now comes from.

- [ ] **Step 1: Write the failing widget tests.**
  - Extend `pumpPdf` with an optional `Future<Uint8List> Function(PdfDetailRequest)? detail` that overrides `pdfPageDetailProvider`. Record every request in a `detailRequests` list cleared per test; by default return `onePng`.
  - Run each test below with `variant: TargetPlatformVariant.only(TargetPlatform.macOS)` unless it says Android.
  - The test view is 800x600 logical at the default devicePixelRatio of 3.0, so fit width wants 2400 px against a 2048 base: a layer is wanted.

```dart
testWidgets('asks for the visible part of the page once movement stops', (tester) async {
  await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
  await tester.pumpAndSettle();
  await tester.pump(PdfRestSignal.quiet);
  await tester.pump();
  final request = detailRequests.single;          // only page 1 fills the view
  expect(request.page, 0);
  expect(request.width, 2400);
  expect(request.region.left, 0);
  expect(request.region.right, 1);
  expect(request.region.top, 0);
}, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

testWidgets('nothing is asked while scrolling', (tester) async {
  await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
  await tester.pumpAndSettle();
  await tester.pump(PdfRestSignal.quiet);
  detailRequests.clear();
  final gesture = await tester.startGesture(tester.getCenter(find.byType(BlockList)));
  for (var i = 0; i < 5; i++) {
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(detailRequests, isEmpty);
  await gesture.up();
  await tester.pumpAndSettle();
  await tester.pump(PdfRestSignal.quiet);
  await tester.pump();
  expect(detailRequests, isNotEmpty);
}, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

testWidgets('no layer when the page bitmap is already sharp', (tester) async {
  tester.view.devicePixelRatio = 1;               // 800 px wanted, 800 px rendered
  addTearDown(tester.view.resetDevicePixelRatio);
  await pumpPdf(tester, open: () async => Ok(document(3)), detail: record);
  await tester.pumpAndSettle();
  await tester.pump(PdfRestSignal.quiet);
  await tester.pump();
  expect(detailRequests, isEmpty);
}, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

testWidgets('no layer on Android', (tester) async {
  await pumpPdf(tester, open: () async => Ok(document(3)), detail: record);
  await tester.pumpAndSettle();
  await tester.pump(PdfRestSignal.quiet);
  await tester.pump();
  expect(detailRequests, isEmpty);
});  // default test platform is Android

testWidgets('the layer sits over the region it shows', (tester) async {
  await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
  await tester.pumpAndSettle();
  await tester.pump(PdfRestSignal.quiet);
  await tester.pumpAndSettle();
  final region = detailRequests.single.region;
  final page = tester.getRect(find.byType(AspectRatio).first);
  final layer = tester.getRect(find.byKey(const Key('pdf-detail')));
  expect(layer.left, closeTo(page.left + region.left * page.width, 0.5));
  expect(layer.top, closeTo(page.top + region.top * page.height, 0.5));
  expect(layer.width, closeTo(region.width * page.width, 0.5));
  expect(layer.height, closeTo(region.height * page.height, 0.5));
}, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

testWidgets('zooming drops the old layer at once and asks only for the final width', (tester) async {
  await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
  await tester.pumpAndSettle();
  await tester.pump(PdfRestSignal.quiet);
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('pdf-detail')), findsOneWidget);
  detailRequests.clear();

  sendToFocus(const ResizeIntent(SizeStep.larger));
  await tester.pump();
  expect(find.byKey(const Key('pdf-detail')), findsNothing);
  sendToFocus(const ResizeIntent(SizeStep.larger));
  await tester.pumpAndSettle();
  await tester.pump(PdfRestSignal.quiet);
  await tester.pump();

  expect(detailRequests.map((r) => r.width).toSet(), {(2400 * 1.5625).round()});
}, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

testWidgets('closing the viewer during the quiet period asks for nothing', (tester) async {
  await pumpPdf(tester, open: () async => Ok(document(3)), detail: record);
  await tester.pumpAndSettle();
  await tester.pumpWidget(const SizedBox());
  await tester.pump(PdfRestSignal.quiet);
  expect(detailRequests, isEmpty);
  expect(tester.takeException(), isNull);
}, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
```

  Here `record` is a function that adds the request to `detailRequests` and returns `onePng`. If an exact number above turns out wrong for the real layout, fix the test's number with a comment showing the arithmetic. Never weaken the assertion.

- [ ] **Step 2: Run** `flutter test test/features/viewer/presentation/pdf_viewer_screen_test.dart`. Expected: the new tests fail, because no detail request is made and no `pdf-detail` layer appears. Existing tests pass.

- [ ] **Step 3: Implement the wiring described in Interfaces.**

- [ ] **Step 4: Run the file, then `dart format .`, `flutter analyze` and `flutter test`.** Expected: 0 issues; all pass.

- [ ] **Step 5: Smoke-test the Mac build.** Run `flutter build macos --debug`. Expected: it builds. The manual checks (⌘= to 3x on a Retina display, sharp after a stop, smooth scrolling, flat memory) are the owner's; list them in the report.

- [ ] **Step 6: Commit.** `feat(viewer): lay a sharp render over zoomed PDF pages on macOS and iOS`
