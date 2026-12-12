# macOS Polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close the macOS follow-ups parked when PR #20 was reviewed:
- standard menus (Edit, File > Close, Settings, Help);
- PDF zoom from the View menu;
- several files opened at once no longer stack viewers;
- the hand-over copy moves off the main thread;
- the PDF renders without an intermediate image;
- a real test of the container check;
- a macOS-shaped app icon.

**Architecture:** The menu bar stays in `AppMenuBar`, mounted by `LibraryScreen` (the root route). Commands that depend on the visible screen are Flutter `Intent`s. The menu sends them to the primary focus. A screen that can handle one wraps its content in `Actions` plus an autofocused `Focus`. When nobody handles a command, the menu falls back to its own behaviour: text size, or closing the window. The native changes stay inside `macos/Runner/`.

**Tech Stack:** Flutter 3.50 / Dart 3.14, Riverpod codegen, Swift + AppKit + PDFKit, Swift Testing, a Swift script for icon generation.

**Spec:** Several sources together:
- `CLAUDE.md`;
- the parked list (ruling R12) in PR #20 (https://github.com/FIRE-ICEBERG/mdviewer/pull/20);
- `docs/superpowers/plans/2026-12-12-macos-support.md`;
- the user's decisions:
  - stacked branch `feat/macos-polish`, with its PR based on `feat/macos-support`;
  - menus: Edit (Copy, Select All, Find), File > Close ⌘W, App > Settings… ⌘,, Help > Folio Support;
  - View size commands zoom the PDF when a PDF is showing;
  - the macOS icon is generated from the existing artwork and shown to the user before it is committed.

## Global Constraints

- Every user-visible string goes through `AppLocalizations` (en, ko). Import `package:material_ui/material_ui.dart`. Use `const new(...)`. No `dynamic`.
- Every menu stays macOS-only: `AppMenuBar` returns `child` unchanged on other platforms. Behaviour on iOS and Android must not change, apart from Task 4 (several files opened together), which applies on every platform by design.
- Links open only through `safeLinkUri` (`lib/core/security/link_policy.dart`) and `linkOpenerProvider` (`lib/features/viewer/presentation/viewer_providers.dart`). The support URL is `https://agle.xyz/`, the same as `fastlane/metadata/mac/*/support_url.txt`.
- The native rules in CLAUDE.md "Files from other apps" still hold: open first, reject container files, apply the 10 MB limit to the bytes copied, use the fixed target name. Payloads keep the same shapes.
- PDF render caps stay at width 2048 and height 4096 (`PdfPlugin.renderSize`).
- Before every commit: `dart format .`, `flutter analyze` (0 issues), `flutter test`. Swift changes also run `flutter build macos --debug && xcodebuild test -workspace macos/Runner.xcworkspace -scheme Runner -destination 'platform=macOS'`.

## Review Focus

1. **⌘C, ⌘A or ⌘F with no focused screen**, for example in the library with nothing selected, must do nothing and must not throw. `FocusManager.instance.primaryFocus` or its context can be null.
2. **⌘W on the library** closes the window, which quits the app. ⌘W in a viewer only goes back. If the viewer's search is open, it closes the search first, as the back button does.
3. **PDF zoom at its limits**: ⌘= at the maximum and ⌘- at the minimum stay put. ⌘0 returns to fit-width. The bitmap request never exceeds 2048 px.
4. **Opening three files at once from Finder**: all three are imported into the library and only the last is shown. Back goes to the library, not to earlier documents.
5. **A slow or large hand-over** must not block the UI. Payload order must be preserved for files opened in sequence.

---

### Task 1: Menu commands routed to the visible screen (Edit menu, Find)

**Files:**
- Create: `lib/core/menu_intents.dart`
- Modify: `lib/features/library/presentation/app_menu_bar.dart`, `lib/features/viewer/presentation/viewer_screen.dart`, `lib/l10n/app_en.arb`, `lib/l10n/app_ko.arb`
- Test: `test/features/library/presentation/app_menu_bar_test.dart`, `test/features/viewer/presentation/viewer_toc_search_test.dart`

**Interfaces:**
- Produces in `lib/core/menu_intents.dart`:
  - `class FindIntent extends Intent { const new(); }`
  - `class CloseDocumentIntent extends Intent { const new(); }`
  - `enum SizeStep { larger, smaller, actual }`
  - `class ResizeIntent extends Intent { const new(this.step); final SizeStep step; }`
  - `bool sendToFocus(Intent intent)`: invokes the intent on `FocusManager.instance.primaryFocus?.context`. It returns true when an enabled action handled it, and false otherwise, including when there is no focus or context. It never throws.
- `AppMenuBar` sends commands through `sendToFocus`. When `ResizeIntent` is not handled, the menu falls back to the current font-scale change.
- `ViewerScreen` wraps its content in `Actions({FindIntent: open search, CloseDocumentIntent: close search if open, else maybePop})` plus `Focus(autofocus: true)`.
- New ARB keys (en / ko): `menuEdit` Edit / 편집, `menuCopy` Copy / 복사, `menuSelectAll` Select All / 모두 선택, `menuFind` Find… / 찾기….

- [ ] **Step 1: Write the failing tests.** Use `TargetPlatformVariant.only(TargetPlatform.macOS)` and the existing menu-channel stub.
  - `'Edit menu has Copy ⌘C, Select All ⌘A and Find ⌘F'`: check labels and shortcuts.
  - `'Copy sends CopySelectionTextIntent to the focused widget'`: put a focused `Actions` probe under `AppMenuBar` and assert it received `CopySelectionTextIntent.copy`.
  - `'Select All sends SelectAllTextIntent'`, built the same way.
  - `'commands with no focus do nothing'`: unfocus everything, then invoke Copy, Select All and Find. There must be no exception.
  - `'Larger Text falls back to the text size when no screen handles it'`: fontScale goes 1.0 → 1.1.
  - In `viewer_toc_search_test.dart`, `'Find opens the search field'`: invoke `FindIntent` via `sendToFocus` on a pumped ViewerScreen. The search TextField then appears.
- [ ] **Step 2: Run** the tests and confirm they FAIL.
- [ ] **Step 3: Implement.** The Edit menu sits between File and View. Copy sends `CopySelectionTextIntent.copy`, Select All sends `SelectAllTextIntent(SelectionChangedCause.keyboard)`, and Find sends `FindIntent()`. Run `flutter gen-l10n`.
- [ ] **Step 4: Run** `flutter test`, `flutter analyze` and `flutter build macos --debug`. Expect PASS and a successful build.
- [ ] **Step 5: Commit** `feat(macos): edit menu and find, routed to the visible screen`.

### Task 2: File > Close ⌘W, Settings… ⌘, and Help > Folio Support

**Files:**
- Create: `lib/core/window_channel.dart`
- Modify: `macos/Runner/MainFlutterWindow.swift`, `lib/features/library/presentation/app_menu_bar.dart`, `lib/features/library/presentation/library_screen.dart`, `lib/features/viewer/presentation/pdf_viewer_screen.dart`, the ARB files
- Test: `test/features/library/presentation/app_menu_bar_test.dart`, `test/core/window_channel_test.dart`, `test/features/viewer/presentation/pdf_viewer_screen_test.dart`, `test/quality/platform_config_test.dart`

**Interfaces:**
- Consumes `sendToFocus` and `CloseDocumentIntent` from Task 1.
- Produces `const String windowChannelName = 'xyz.agle.mdviewer/window';` and `Future<void> closeWindow()` in `window_channel.dart`. `closeWindow` invokes `close`. A `PlatformException` or `MissingPluginException` is swallowed.
- Native side: `MainFlutterWindow` registers a `FlutterMethodChannel(windowChannelName)`. Its `close` method calls `self.performClose(nil)`.
- `AppMenuBar` gains three callbacks: `required VoidCallback onSettings`, `required VoidCallback onSupport`, `required VoidCallback onCloseWindow`.
  - Close ⌘W calls `sendToFocus(const CloseDocumentIntent())`. If nothing handles it, the menu falls back to `onCloseWindow`.
  - The app menu gains "Settings… ⌘," after About, in its own group, wired to `onSettings`.
  - A new Help menu holds "Folio Support", wired to `onSupport`.
- `LibraryScreen` wires these up:
  - `onSettings` pushes `SettingsScreen`, unless it is already on top.
  - `onSupport` runs `safeLinkUri('https://agle.xyz/')` and then `linkOpenerProvider`.
  - `onCloseWindow` calls `closeWindow`.
- `PdfViewerScreen` handles `CloseDocumentIntent` with `maybePop`, wrapped in `Actions` plus `Focus(autofocus: true)` like ViewerScreen.
- New ARB keys (en / ko): `menuClose` Close / 닫기, `menuSettings` Settings… / 설정…, `menuHelp` Help / 도움말, `menuSupport` Folio Support / Folio 지원.

- [ ] **Step 1: Write the failing tests.**
  - `'Close ⌘W closes the window from the library'`: no handler, so the fake `onCloseWindow` is called once.
  - `'Close ⌘W goes back from a viewer'`: pump a pushed ViewerScreen and invoke Close. The library is visible again and `onCloseWindow` was not called.
  - `'Close ⌘W closes the search first'`: with search open, the first Close hides the search and the screen stays.
  - `'Settings… ⌘, opens settings once'`: invoke it twice and check one SettingsScreen.
  - `'Folio Support opens https://agle.xyz/ externally'`: override `linkOpenerProvider` and assert the URI.
  - Window-channel test: mock `xyz.agle.mdviewer/window` and assert `close` was invoked. A missing plugin must not throw.
  - Quality test: `MainFlutterWindow.swift` contains `xyz.agle.mdviewer/window` and `performClose`.
- [ ] **Step 2: Run** the tests and confirm they FAIL.
- [ ] **Step 3: Implement**, then run `flutter gen-l10n`.
- [ ] **Step 4: Run** `flutter test`, `flutter analyze` and `flutter build macos --debug`.
- [ ] **Step 5: Commit** `feat(macos): close, settings and support menu items`.

### Task 3: View size commands zoom the PDF

**Files:**
- Modify: `lib/features/viewer/presentation/pdf_viewer_screen.dart`, `lib/features/viewer/presentation/pdf_providers.dart` (then run build_runner)
- Test: `test/features/viewer/presentation/pdf_viewer_screen_test.dart`, `test/features/viewer/presentation/pdf_providers_test.dart`

**Interfaces:**
- Consumes `ResizeIntent` and `SizeStep` from Task 1.
- Produces `@riverpod class PdfZoom` (autoDispose, family on `DocumentSource`) in `pdf_providers.dart`. The state is a `double`, starting at 1.0. It has these members:
  - `void apply(SizeStep step)`: larger multiplies the zoom by 1.25, smaller divides it by 1.25, and actual resets it to 1.0.
  - The zoom is clamped to [`minZoom` 0.5, `maxZoom` 3.0] and rounded to 2 decimals.
- `PdfViewerScreen` handles `ResizeIntent` by calling `pdfZoomProvider(source).notifier.apply`.
- `_PageList` lays pages out at `viewportWidth * zoom`:
  - Below 1.0, the column is centered.
  - Above 1.0, the list sits in a horizontal `SingleChildScrollView` that is `viewportWidth * zoom` wide.
  - The render request width is `(viewportWidth * zoom * dpr).round().clamp(1, maxRenderWidth)`.

- [ ] **Step 1: Write the failing tests.**
  - Provider tests:
    - `'zoom steps by 1.25 and clamps to [0.5, 3.0]'`: start at 1.0. Larger gives 1.25. Repeating it stops at 3.0. Smaller repeated stops at 0.5. Actual returns 1.0.
  - Screen tests, using the existing fake PDF setup in `pdf_viewer_screen_test.dart`:
    - `'⌘= in a PDF zooms the pages, not the text'`: invoke `ResizeIntent(SizeStep.larger)` via `sendToFocus`. The page width becomes 1.25× and fontScale is unchanged.
    - `'zoomed pages request a wider bitmap, capped at 2048'`: the recorded render width grows with the zoom and never exceeds 2048.
    - `'⌘0 returns to fit width'`.
- [ ] **Step 2: Run** the tests and confirm they FAIL.
- [ ] **Step 3: Implement.** Run `dart run build_runner build --delete-conflicting-outputs`. Each page keeps its own InteractiveViewer for pinch.
- [ ] **Step 4: Run** `flutter test` and `flutter analyze`.
- [ ] **Step 5: Commit** `feat(viewer): zoom PDF pages from the view menu`.

### Task 4: Files opened together show only the last one

**Files:**
- Modify: `lib/features/library/presentation/library_screen.dart`
- Test: `test/features/library/presentation/library_screen_test.dart`

**Interfaces:**
- Changes `LibraryScreen.importAndOpen(ref, navigator, source, {bool Function()? stillWanted})`. After the import completes, it pushes only if `stillWanted?.call() ?? true`.
- `_LibraryScreenState` keeps an `int _handOvers` counter. Each `_openIncoming` increments it, captures the value, and passes `stillWanted: () => mounted && captured == _handOvers`. Rejections keep their current behaviour.

- [ ] **Step 1: Write the failing test** `'several files handed over at once: all imported, only the last shown'`.
  - Use pumpApp with a `StreamController<IncomingFile>` as `incoming` and an in-memory recents fake.
  - Add three `IncomingDocument`s in the same frame, then settle.
  - Expect 3 recents and exactly one viewer route showing the third file's name. One back returns to the library.
- [ ] **Step 2: Run** the test and confirm it FAILS.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` and `flutter analyze`.
- [ ] **Step 5: Commit** `fix(library): files opened together show only the last one`.

### Task 5: Hand-over copy off the main thread, and a real container-check test

**Files:**
- Modify: `macos/Runner/AppDelegate.swift` (`IncomingFilesPlugin`)
- Test: `macos/RunnerTests/RunnerTests.swift`

**Interfaces:**
- Consumes `IncomingFilesPlugin.openRegularFile(at:container:)`, `importFile(at:)` and `pending`/`eventSink` as they exist today.
- Produces a private serial `DispatchQueue(label: "xyz.agle.mdviewer/incoming")`.
  - `handleOpen(_:)` keeps the file URLs and returns `true` straight away.
  - Each URL's `importFile` runs on that queue.
  - Each payload is delivered on the main queue, through `eventSink` or appended to `pending`, in the order the URLs arrived.
  - `pending`, `eventSink`, `getInitialFile` and `onListen` are touched only on main.

- [ ] **Step 1: Write the failing tests.** Use Swift Testing with temp directories.
  - `testRejectsFileReachedThroughLinkIntoContainer`:
    - container = the canonical path of temp dir A, which holds `doc.md`;
    - temp dir B, outside A, holds `link.md` → `A/doc.md`;
    - `openRegularFile(at: B/link.md, container: <A>)` is nil;
    - `openRegularFile(at: A/doc.md, container: <B>)` is non-nil.
  - `testDeliversPayloadsInOrderOffMain`:
    - Call `plugin.handleOpen([url1, url2])` with no listener.
    - Wait up to 2 s, polling `pending` on main.
    - Assert two payloads whose `name`s are in URL order.
    - Assert `handleOpen` returned before the copy finished. Use a test-only hook if needed, e.g. an internal `importQueue` you can `sync` on.
- [ ] **Step 2: Run** the Swift tests and confirm they FAIL. The link test may already pass; if so, record that it pins behaviour.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the Swift tests, `flutter test` and `flutter analyze`.
- [ ] **Step 5: Commit** `fix(macos): copy handed-over files off the main thread`.

### Task 6: PDF pages drawn straight into the bitmap

**Files:**
- Modify: `macos/Runner/AppDelegate.swift` (`PdfPlugin.render`)
- Test: `macos/RunnerTests/RunnerTests.swift`

**Interfaces:**
- Make the render path testable: `static func renderPNG(page: PDFPage, requestedWidth: Int) -> Data?`, used by `render(id:pageIndex:width:)`.
- It draws with `page.draw(with: .mediaBox, to: cgContext)` after scaling to the bitmap and applying `page.transform(for: .mediaBox)`, so the page's own rotation is kept.
- There is no intermediate `NSImage`. The white opaque fill and `renderSize` stay.

- [ ] **Step 1: Write the failing tests.**
  - Build a one-page PDF in memory with `CGContext(consumer:mediaBox:)`: a 200×100 pt media box, a red 20×20 square in the top-left corner and a white background. Load it with `PDFDocument(data:)`.
  - `testRenderPNGHasRequestedSize`: width 400 gives a PNG of 400×200 px.
  - `testRenderPNGKeepsOrientation`: decode the PNG with `NSBitmapImageRep`. The pixel near (5, 5) from the top-left is red, and the pixel near the bottom-right is white.
  - `testRenderPNGHonoursPageRotation`: set `page.rotation = 90`. The output is 100:200 in aspect, and the red square ends up in the top-right corner.
- [ ] **Step 2: Run** the tests and confirm they FAIL (`renderPNG` is undefined).
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the Swift tests.
- [ ] **Step 5: Commit** `perf(macos): draw PDF pages straight into the bitmap`.

### Task 7: macOS-shaped app icon from the existing artwork

**Files:**
- Create: `tool/macos_icon/make_icon.swift`, `assets/icons/app_icon_macos.png`
- Modify: `flutter_launcher_icons.yaml` (`macos.image_path`), `macos/Runner/Assets.xcassets/AppIcon.appiconset/*`, `assets/icons/README.md` (one line on how the macOS master is made)

**Interfaces:**
- `swift tool/macos_icon/make_icon.swift assets/icons/app_icon.png assets/icons/app_icon_macos.png` writes the master. The template:
  - a 1024×1024 transparent canvas;
  - the artwork scaled into an 824×824 rounded rectangle with corner radius 185, centered with a 100 px inset and clipped to that shape;
  - a soft drop shadow: black at 30% opacity, 28 px blur, offset 0 by −12 px.

- [ ] **Step 1:** Write the script and run it. Check the output with `sips -g pixelWidth -g pixelHeight` (1024×1024) and `sips -g hasAlpha` (yes).
- [ ] **Step 2:** Point `macos.image_path` at the new master, run `dart run flutter_launcher_icons`, and confirm that only `macos/…/AppIcon.appiconset` changed under `macos/`, plus nothing under ios/ or android/.
- [ ] **Step 3: User check.** The controller shows the generated 1024 master to the user before this task is committed. If the user rejects it, revert this task.
- [ ] **Step 4:** Run `flutter build macos --debug`.
- [ ] **Step 5: Commit** `feat(macos): macOS-shaped app icon`.
