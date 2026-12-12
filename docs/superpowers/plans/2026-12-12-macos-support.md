# macOS Native Support Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship Folio as a sandboxed native macOS app on the Mac App Store under the existing bundle ID (universal purchase), with PDF viewing, Finder "Open With", trackpad text sizing, a localized menu bar, TestFlight upload and store listing.

**Architecture:** Add a `macos/` Flutter runner. The two native channels (`xyz.agle.mdviewer/pdf`, `xyz.agle.mdviewer/incoming_files`) get macOS Swift implementations that mirror `ios/Runner/AppDelegate.swift` with the same payload shapes, so the Dart side is unchanged. Desktop-only behaviour (menu bar, trackpad pinch) lives in Dart behind `defaultTargetPlatform` or pointer kind. Release goes through new `fastlane mac` lanes.

**Tech Stack:** Flutter 3.50 / Dart 3.14, Swift + AppKit + PDFKit (macOS 12.0, Flutter template default), Riverpod codegen, fastlane (`build_mac_app`, `upload_to_testflight`, `upload_to_app_store`), headless Chrome for store frames.

**Spec:** `CLAUDE.md` (all security invariants and native-channel rules apply to macOS) and the platform survey at `/Users/seolhochoi/.claude/plans/glowing-exploring-crown.md`. Decisions made with the user: Mac App Store, same bundle ID `xyz.agle.mdviewer` (universal purchase); store listing work is in scope.

## Global Constraints

- Bundle ID `xyz.agle.mdviewer`; product name `Folio` (`PRODUCT_NAME` in `macos/Runner/Configs/AppInfo.xcconfig`).
- `MACOSX_DEPLOYMENT_TARGET = 12.0`.
- App Sandbox on. Release entitlements are exactly: `com.apple.security.app-sandbox`, `com.apple.security.files.user-selected.read-only`, `com.apple.security.network.client`. No write access, no downloads folder, no `network.server` in Release.
- No WebView, no `NSAppTransportSecurity`, no `NS*UsageDescription`, `ITSAppUsesNonExemptEncryption = false`.
- `maxBytes = 10 * 1024 * 1024` in Swift must equal `maxDocumentBytes` (`lib/features/viewer/data/document_loader.dart:11`); enforced on bytes actually copied.
- PDF render caps: width 2048 px (`PdfViewerScreen.maxRenderWidth`), height 4096 px.
- Accepted extensions, in order: `md, markdown, txt, html, htm, pdf` (`openableDocumentExtensions`).
- Never use a sender-supplied name as a path; copies go to `<tmp>/incoming/<uuid>/document`.
- Every user-visible string through `AppLocalizations` (en, ko). Import `package:material_ui/material_ui.dart`. `const new(...)` constructors.
- `dart format .`, `flutter analyze` (0 issues), `flutter test` before every commit. Swift tests via `xcodebuild test` (command in Task 2).

## Review Focus

1. **Cold start from Finder "Open With" / Dock drop** while Folio is not running: the document must open once the UI is up, not be lost. Covered by the pending queue in Task 3 and the manual check in Task 9.
2. **A file inside Folio's own container** handed over (`open -a Folio ~/Library/Containers/xyz.agle.mdviewer/...`) must be rejected as unreadable. Covered by the `isHandedOver` Swift test (Task 3).
3. **A file that is (or grows to) more than 10 MB** must give `tooLargeBytes` and leave no partial copy behind. Covered by the `copyLimited` Swift test (Task 3).
4. **A hostile PDF page with an extreme aspect ratio** must never produce a bitmap over 2048×4096. Covered by the `renderSize` Swift test (Task 2).
5. **A two-finger trackpad scroll** (pan without scale) must scroll, not resize the text. Covered by the trackpad pan test (Task 5).

---

### Task 1: macOS runner, entitlements and platform config

**Files:**
- Create: `macos/` (via `flutter create`), `macos/Runner/PrivacyInfo.xcprivacy`
- Modify: `macos/Runner/Configs/AppInfo.xcconfig`, `macos/Runner/Release.entitlements`, `macos/Runner/DebugProfile.entitlements`, `macos/Runner/Info.plist`, `macos/Runner/MainFlutterWindow.swift`, `macos/Runner.xcodeproj/project.pbxproj` (privacy manifest in Resources), `flutter_launcher_icons.yaml`, `pubspec.yaml` (description)
- Test: `test/quality/platform_config_test.dart`

**Interfaces:**
- Produces: `macos/Runner.xcworkspace`, scheme `Runner`, Swift module `Folio` (for `@testable import Folio` in later tasks); `MainFlutterWindow.awakeFromNib` as the place later tasks register plugins.

- [ ] **Step 1: Write the failing quality tests.** Add `group('macOS', ...)` to `platform_config_test.dart`:
  - `'Release entitlements grant sandbox, picked-file reading and outgoing network only'`: parse every `<key>…</key>` in `macos/Runner/Release.entitlements`; expect the set `{'com.apple.security.app-sandbox', 'com.apple.security.files.user-selected.read-only', 'com.apple.security.network.client'}`.
  - `'Debug entitlements add only what hot reload needs'`: keys of `DebugProfile.entitlements` equal the Release set plus `com.apple.security.cs.allow-jit` and `com.apple.security.network.server`.
  - `'Info.plist registers Markdown, plain text, HTML and PDF as a viewer'`: `macos/Runner/Info.plist` contains `CFBundleDocumentTypes`, `net.daringfireball.markdown`, `public.plain-text`, `public.html`, `com.adobe.pdf`, `<string>Viewer</string>`, `<string>Alternate</string>`, and `UTImportedTypeDeclarations`.
  - `'Info.plist keeps ATS defaults, asks for no permission and declares exempt encryption'`: same three assertions as the iOS group, against the macOS plist.
  - `'Info.plist sets the Mac App Store category'`: matches `<key>LSApplicationCategoryType</key>\s*<string>public.app-category.productivity</string>`.
  - `'targets macOS 12 under the shared bundle ID as Folio'`: pbxproj contains `MACOSX_DEPLOYMENT_TARGET = 12.0;`; `AppInfo.xcconfig` contains `PRODUCT_BUNDLE_IDENTIFIER = xyz.agle.mdviewer` and `PRODUCT_NAME = Folio`.
  - `'privacy manifest declares no tracking and is bundled'`: same assertions as the iOS privacy-manifest test, for `macos/Runner/PrivacyInfo.xcprivacy` and `macos/Runner.xcodeproj/project.pbxproj`.

- [ ] **Step 2: Run** `flutter test test/quality/platform_config_test.dart`. Expected: the macOS group FAILS (files missing).

- [ ] **Step 3: Generate the runner.** `flutter create --platforms=macos --org xyz.agle --project-name mdviewer .` Read `git status` and `git diff`: `lib/`, `test/` and `pubspec.yaml` must come out unchanged (revert anything `flutter create` touched outside `macos/` and `.metadata`).

- [ ] **Step 4: Configure.**
  - `AppInfo.xcconfig`: `PRODUCT_NAME = Folio`, `PRODUCT_BUNDLE_IDENTIFIER = xyz.agle.mdviewer`.
  - Entitlements as in Step 1.
  - `Info.plist`: copy `CFBundleDocumentTypes` and `UTImportedTypeDeclarations` from `ios/Runner/Info.plist`; add `LSApplicationCategoryType`, `ITSAppUsesNonExemptEncryption = false`.
  - `PrivacyInfo.xcprivacy`: copy of the iOS file, added to the Runner target's Resources build phase.
  - `MainFlutterWindow.awakeFromNib`: `minSize = NSSize(width: 480, height: 600)`; on first launch, content size 1280×800, centered.
  - `flutter_launcher_icons.yaml`: `macos: { generate: true, image_path: assets/icons/app_icon.png }`, then `dart run flutter_launcher_icons`.
  - `pubspec.yaml` description: `"Markdown viewer for iOS, Android and macOS"`.

- [ ] **Step 5: Run** `flutter test test/quality/` → PASS; `flutter build macos --debug` → succeeds; `flutter run -d macos` → the library screen appears, and the picker opens a `.md` file and renders it (the picker needs the read-only entitlement; incoming files and PDF are expected to fail until Tasks 2 and 3).

- [ ] **Step 6: Commit** `feat(macos): add sandboxed macOS runner under the shared bundle ID`.

### Task 2: PDF channel on macOS

**Files:**
- Modify: `macos/Runner/MainFlutterWindow.swift` (register), `macos/Runner/AppDelegate.swift` (add `PdfPlugin`, as iOS keeps its plugins in `AppDelegate.swift`), `macos/RunnerTests/RunnerTests.swift`, `lib/features/viewer/data/pdf_document.dart` (doc comment names macOS)
- Test: `macos/RunnerTests/RunnerTests.swift`, `test/quality/platform_config_test.dart`

**Interfaces:**
- Consumes: the channel contract in `pdf_document.dart` (`open` → `{id, pageSizes: Float64List}` | `{error: 'protected'|'unreadable'}`; `render {id, page, width}` → PNG bytes | `FlutterError(code: 'render')`; `close {id}`).
- Produces: `final class PdfPlugin: NSObject, FlutterPlugin` with `static let maxRenderWidth = 2048`, `static let maxRenderHeight: CGFloat = 4096`, and the internal (testable) `static func renderSize(pageSize: CGSize, requestedWidth: Int) -> CGSize?`.

- [ ] **Step 1: Write the failing tests.**
  - Swift (`@testable import Folio`): `testRenderSizeKeepsAspectRatio` (page 612×792, width 1000 → 1000×1295); `testRenderSizeCapsWidth` (width 5000 → width 2048); `testRenderSizeCapsExtremeHeight` (page 1×100000, width 2048 → height 4096, width ≥ 1); `testRenderSizeRejectsEmptyPage` (0×792 → nil); `testRenderSizeClampsNonPositiveWidth` (width 0 → width 1).
  - Dart quality: `'macOS PDF limits match Dart'`: the macOS `AppDelegate.swift` contains `maxRenderWidth = ${PdfViewerScreen.maxRenderWidth}` and `maxRenderHeight: CGFloat = 4096`.

- [ ] **Step 2: Run** `flutter build macos --debug && xcodebuild test -workspace macos/Runner.xcworkspace -scheme Runner -destination 'platform=macOS'`. Expected: FAIL (`PdfPlugin` undefined).

- [ ] **Step 3: Implement `PdfPlugin`.** Port the iOS class line for line (serial queue, `open`, `close`, `displaySize`, results posted on main). Use `renderSize` for the bounds math. Rendering: `page.thumbnail(of:for: .mediaBox)` (handles rotation and the PDF coordinate flip) drawn into an `NSBitmapImageRep` of exactly `w×h` pixels on a white-filled `NSGraphicsContext`, encoded with `representation(using: .png, properties: [:])`. Register in `MainFlutterWindow.awakeFromNib` after `RegisterGeneratedPlugins`: `PdfPlugin.register(with: flutterViewController.registrar(forPlugin: "Pdf"))`.

- [ ] **Step 4: Run** the Swift tests and `flutter test test/quality/` → PASS. `flutter run -d macos`, open a multi-page PDF (one with a rotated page if available) → pages render upright, white background; a password-protected PDF shows the protected message.

- [ ] **Step 5: Commit** `feat(macos): render PDF pages with PDFKit over the pdf channel`.

### Task 3: Incoming files on macOS (Finder "Open With", Dock drop)

**Files:**
- Modify: `macos/Runner/AppDelegate.swift` (add `IncomingFilesPlugin`), `macos/Runner/MainFlutterWindow.swift` (register), `lib/features/library/data/incoming_files.dart` (doc comment), `CLAUDE.md` ("Files from other apps" section)
- Test: `macos/RunnerTests/RunnerTests.swift`, `test/quality/platform_config_test.dart`

**Interfaces:**
- Consumes: payloads decoded by `parseIncomingFile` (`{path, name}`, `{name, tooLargeBytes: Int|null}`, `{name, unreadable: true}`), method `getInitialFile`, event channel `xyz.agle.mdviewer/incoming_files/events`.
- Produces: `final class IncomingFilesPlugin: NSObject, FlutterPlugin, FlutterStreamHandler, FlutterAppLifecycleDelegate` with `static let maxBytes = 10 * 1024 * 1024` and these internal helpers:
  - `static func displayName(_ raw: String) -> String`, same rule as iOS.
  - `static func isInside(_ path: String, _ directory: String) -> Bool`, compared by path component.
  - `static func isHandedOver(openedPath: String, container: String) -> Bool`, which is true when the file is outside the app container.
  - `enum CopyOutcome { case copied(bytes: Int), tooLarge }`
  - `static func copyLimited(from input: FileHandle, to target: URL, maxBytes: Int) throws -> CopyOutcome`. It removes `target` when the copy goes over the limit.

- [ ] **Step 1: Write the failing tests.**
  - Swift: `testDisplayNameKeepsAcceptedExtension` (`notes.MD` → `notes.MD`); `testDisplayNameAppendsTxt` (`main.c` → `main.c.txt`, `""` → `document.txt`); `testIsInsideComparesComponents` (`/a/Inbox-evil/x` not inside `/a/Inbox`; `/a/Inbox/x` inside); `testRejectsFileInsideContainer` (`isHandedOver(openedPath: "/c/Data/tmp/x", container: "/c")` false; `/Users/u/x.md` true); `testCopyStopsAtLimit` (temp file of 11 bytes, `maxBytes: 10` → `.tooLarge`, target no longer exists); `testCopyWithinLimit` (10 bytes, `maxBytes: 10` → `.copied(bytes: 10)`, target content equal).
  - Dart quality: `'match openableDocumentExtensions on macOS'` (macOS `AppDelegate.swift` contains `["md", "markdown", "txt", "html", "htm", "pdf"]`); `'macOS size limit matches maxDocumentBytes'` (`expect(maxDocumentBytes, 10 * 1024 * 1024)` and the Swift file contains `maxBytes = 10 * 1024 * 1024`).

- [ ] **Step 2: Run** the Swift and quality tests. Expected: FAIL.

- [ ] **Step 3: Implement `IncomingFilesPlugin`.** Port the iOS `importFile` flow: open the file first; `fstat` for a regular file; take the real path from `F_GETPATH`; check it with `isHandedOver(openedPath:container: canonicalPath(NSHomeDirectory()))` (the sandbox container); check the size snapshot; then `copyLimited` into `<tmp>/incoming/<uuid>/document`. Wrap it in `startAccessingSecurityScopedResource`. macOS has no Inbox, so drop `removeInboxCopy`. Deliver through `handleOpen(_ urls: [URL]) -> Bool` (only file URLs). Buffer into `pending` until `onListen`, as iOS does. `getInitialFile` drains `pending`. On `register`, remove `<tmp>/incoming` and call `registrar.addApplicationDelegate(instance)`. Register it in `MainFlutterWindow.awakeFromNib`, before `super.awakeFromNib()`, so the delegate exists before `application(_:open:)` fires on a cold start.

- [ ] **Step 4: Run** the tests → PASS. Manual check: with Folio running, Finder → right-click a `.md` → Open With → Folio opens it. Repeat with Folio quit (cold start) and by dropping a PDF on the Dock icon. Open a 12 MB file → too-large message.

- [ ] **Step 5: Update docs.** In the "Files from other apps" section of `CLAUDE.md`, add the macOS rule: "`IncomingFilesPlugin` in `macos/Runner/AppDelegate.swift` accepts URLs from `application(_:open:)` only, and rejects any file inside the app container." In the `incoming_files.dart` and `pdf_document.dart` doc comments, name the macOS file. Commit `feat(macos): accept documents from Finder over the incoming_files channel`.

### Task 4: File picker filters by extension on macOS

**Files:**
- Modify: `lib/features/library/data/document_picker.dart:19`
- Test: `test/features/library/data/document_picker_test.dart` (create)

**Interfaces:**
- Produces: `bool pickerFiltersByExtension(TargetPlatform platform)` (top-level, `document_picker.dart`).

- [ ] **Step 1: Write the failing test** `'filters by extension on iOS and macOS only'`: true for `TargetPlatform.iOS` and `TargetPlatform.macOS`; false for `android`.
- [ ] **Step 2: Run** `flutter test test/features/library/data/document_picker_test.dart` → FAIL.
- [ ] **Step 3: Implement** the function. In `pick()`, replace `Platform.isIOS` with `pickerFiltersByExtension(defaultTargetPlatform)`. Drop the `dart:io` import if it is now unused. Keep the existing comment about Android.
- [ ] **Step 4: Run** the test → PASS; `flutter analyze` → 0 issues.
- [ ] **Step 5: Commit** `feat(macos): filter the open panel to supported extensions`.

### Task 5: Trackpad pinch changes text size

**Files:**
- Modify: `lib/features/viewer/presentation/document_view.dart` (`_PinchToResize`, ~line 110)
- Test: `test/features/viewer/presentation/viewer_screen_test.dart` (next to the existing pinch tests, ~line 169)

**Interfaces:**
- Consumes: `SettingsNotifier.setFontScale(double)` (`settings_providers.dart:25`), `AppSettings.minFontScale/maxFontScale`.

- [ ] **Step 1: Write the failing tests**, reusing `pumpViewer`, `storedScale` and `fontSize`:
  - `'a trackpad pinch enlarges the text without re-parsing'`: `final g = await tester.createGesture(kind: PointerDeviceKind.trackpad); await g.panZoomStart(center); await g.panZoomUpdate(center, scale: 1.5); await g.panZoomEnd();` → `storedScale > 1`, `loads == 1`.
  - `'a trackpad pinch-in stops at the smallest text size'`: scale 0.2 → `AppSettings.minFontScale`.
  - `'a two-finger trackpad scroll does not resize'`: `panZoomUpdate(center, pan: Offset(0, -200))` with scale left at 1 → `storedScale == 1`.
- [ ] **Step 2: Run** `flutter test test/features/viewer/presentation/viewer_screen_test.dart` → the three new tests FAIL.
- [ ] **Step 3: Implement.** In `_PinchToResize`, add `onPointerPanZoomStart` (record `_startScale` from settings) and `onPointerPanZoomUpdate` (when `event.scale != 1`, call `setFontScale(_startScale * event.scale)`) to the `Listener`. Leave the touch path untouched. Update the class doc comment to mention trackpads.
- [ ] **Step 4: Run** all viewer tests → PASS (the existing touch pinch tests included).
- [ ] **Step 5: Commit** `feat(viewer): resize text with a trackpad pinch`.

### Task 6: Localized macOS menu bar (Open ⌘O, text size ⌘+ ⌘− ⌘0)

**Files:**
- Create: `lib/features/library/presentation/app_menu_bar.dart`
- Modify: `lib/features/library/presentation/library_screen.dart` (wrap the screen; make `_pickAndOpen` reachable from it), `lib/l10n/app_en.arb`, `lib/l10n/app_ko.arb` (then `flutter gen-l10n`)
- Test: `test/features/library/presentation/app_menu_bar_test.dart` (create)

**Interfaces:**
- Consumes: `settingsProvider` / `SettingsNotifier.setFontScale`.
- Produces: `class AppMenuBar extends ConsumerWidget { const new({super.key, required this.onOpen, required this.child}); final VoidCallback onOpen; final Widget child; }`. On `TargetPlatform.macOS` it returns a `PlatformMenuBar`. On any other platform it returns `child` as is. `LibraryScreen` wraps its `Scaffold` in it and stays mounted under pushed routes, so the menu stays available in the viewer.
- New ARB keys (en / ko): `menuFile` File / 파일, `menuOpen` Open… / 열기…, `menuView` View / 보기, `menuLargerText` Larger Text / 텍스트 크게, `menuSmallerText` Smaller Text / 텍스트 작게, `menuActualSize` Actual Size / 실제 크기, `menuWindow` Window / 윈도우.

- [ ] **Step 1: Write the failing widget tests**, all with `variant: TargetPlatformVariant.only(TargetPlatform.macOS)`. Stub the menu channel first with `tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.menu, (_) async => null)`. Pump through `pumpApp`, then read `tester.widget<PlatformMenuBar>(find.byType(PlatformMenuBar)).menus`.
  - `'Open… calls onOpen and is bound to ⌘O'`: the item labelled `menuOpen` has `shortcut == const SingleActivator(LogicalKeyboardKey.keyO, meta: true)`; invoking `onSelected` calls `onOpen` once.
  - `'Larger and Smaller Text step by 0.1 within limits'`: invoking Larger Text from 1.0 sets `fontScale` 1.1; Smaller Text at `minFontScale` stays there. The shortcuts are `meta+equal` and `meta+minus`.
  - `'Actual Size resets the text size'`: from 1.5 to 1.0, with shortcut `meta+digit0`.
  - `'labels are localized'`: under the `ko` locale, the top-level menus read 파일, 보기, 윈도우.
  - Without the variant: `'no menu bar off macOS'` expects `find.byType(PlatformMenuBar)` to find nothing.
- [ ] **Step 2: Run** `flutter test test/features/library/presentation/app_menu_bar_test.dart` → FAIL.
- [ ] **Step 3: Implement.** The menus, in order, are:
  - App menu titled `appTitle`: `about`, `servicesSubmenu`, `hide`, `hideOtherApplications`, `showAllApplications`, `quit`. Each is a `PlatformProvidedMenuItem`, included only when `PlatformProvidedMenuItem.hasMenu(type)` is true.
  - File: Open….
  - View: Larger Text, Smaller Text, Actual Size, then `toggleFullScreen`.
  - Window: `minimizeWindow`, `zoomWindow`.

  Larger Text and Smaller Text call `setFontScale(current ± 0.1)`. The notifier already clamps and rounds.
- [ ] **Step 4: Run** `flutter gen-l10n`, `flutter test`, `flutter analyze` → all pass. Then `flutter run -d macos`, and check that the menu shows Korean labels when the system language is Korean and that ⌘O opens the panel.
- [ ] **Step 5: Commit** `feat(macos): localized menu bar with open and text-size shortcuts`.

### Task 7: fastlane mac lanes and Mac listing text

**Files:**
- Modify: `fastlane/Fastfile`
- Create: `fastlane/metadata/mac/{en-US,ko}/{description,keywords,promotional_text}.txt`

**Interfaces:**
- Consumes: `asc_key` (`fastlane/Fastfile`); `fastlane/screenshots/mac/<locale>/` from Task 8.
- Produces: the lanes `fastlane mac beta`, `fastlane mac status`, `fastlane mac attach_build` and `fastlane mac metadata`, plus the helper `attach_pubspec_build(platform)`, which the iOS `attach_build` lane now calls with `Spaceship::ConnectAPI::Platform::IOS`.

- [ ] **Step 1: Manual prerequisite (owner action).** In App Store Connect → Folio → add the macOS platform to the existing app record, which makes it a universal purchase. Confirm the macOS version is in an editable state.
- [ ] **Step 2: Refactor `attach_build`.** Extract the body into `attach_pubspec_build(platform)`. Pass `platform:` through to both `get_edit_app_store_version` and `Spaceship::ConnectAPI::Build.all` (filter `platform: "MAC_OS"` / `"IOS"`), so that an iOS build with the same number is never attached to the Mac version. Run `fastlane ios attach_build` against the current editable iOS version → same result as before.
- [ ] **Step 3: Add `platform :mac`.**
  - `beta` runs `flutter build macos --release --config-only` (if `--config-only` is not offered, run a full `flutter build macos --release` instead), then `build_mac_app(workspace: "macos/Runner.xcworkspace", scheme: "Runner", export_method: "app-store", output_directory: "build/macos/fastlane", xcargs: auth)` with the same `-allowProvisioningUpdates` API-key flags as iOS, then `upload_to_testflight(api_key:, app_platform: "osx", skip_waiting_for_build_processing: true)`.
  - `status` runs `latest_testflight_build_number(app_identifier: 'xyz.agle.mdviewer', platform: 'osx')`.
  - `attach_build` runs `attach_pubspec_build(MAC_OS)`.
  - `metadata` runs `upload_to_app_store(platform: "osx", metadata_path: "fastlane/metadata/mac", screenshots_path: "fastlane/screenshots/mac", overwrite_screenshots: true, skip_binary_upload: true, submit_for_review: false, run_precheck_before_submit: false, force: true)`.
- [ ] **Step 4: Write the Mac listing text.** Copy the iOS `description`, `keywords` and `promotional_text` for each locale, then change two passages:
  - In en, replace "Pinch to make the text larger or smaller" with "Pinch on the trackpad or press ⌘+ and ⌘− to change the text size".
  - In en, rewrite the "OPEN FROM ANYWHERE" paragraph to: "Press ⌘O, choose Open With in Finder, or drop a document on Folio in the Dock."
  - In ko, make the matching edits: "트랙패드 핀치나 ⌘+ / ⌘−로 글자 크기 조절" and "⌘O로 열거나, Finder의 \"다음으로 열기\", Dock의 Folio 아이콘에 문서를 끌어다 놓을 수 있습니다."
- [ ] **Step 5: Verify.** Run `fastlane mac beta` → the build shows up under TestFlight → macOS. Then run `fastlane mac status`, which prints that build number.
- [ ] **Step 6: Commit** `feat(release): fastlane lanes and listing text for the Mac App Store`.

### Task 8: Mac store screenshots

**Files:**
- Modify: `integration_test/screenshots_test.dart`, `test_driver/integration_test.dart`, `tool/store_screenshots/capture.sh`, `tool/store_screenshots/render.mjs`, `tool/store_screenshots/frame.html`, `.gitignore` (already ignores `/fastlane/screenshots/`; confirm)

**Interfaces:**
- Produces: raw shots at `build/screenshots/raw/macos/<locale>_<scene>.png`, and framed shots at `fastlane/screenshots/mac/<ios-locale>/mac_<scene>.png` (2880×1800).

- [ ] **Step 1: Capture in Dart on macOS.** The `integration_test` macOS plugin has no `captureScreenshot`, so `binding.takeScreenshot` cannot be used there. On macOS, `shot(name)` renders `tester.binding.renderViews.first.debugLayer! as OffsetLayer` through `toImage` at the view's device pixel ratio. It then stores the base64 PNG in `binding.reportData!['screenshots'][name]`. Other platforms keep `takeScreenshot`.
- [ ] **Step 2: Write the shots in the driver.** Add a `responseDataCallback` that decodes `data['screenshots']` and writes each entry to `$SHOT_DIR/<name>.png`. Keep the existing `onScreenshot`.
- [ ] **Step 3: Add the `macos` device.** In `capture.sh`, the `macos` case echoes `macos` (no simulator) and runs with `flutter drive -d macos`. In `render.mjs`, add `mac: { w: 2880, h: 1800, desktop: true, out: (l, n) => \`fastlane/screenshots/mac/${locales[l].ios}/mac_${n}.png\` }` and pass `desktop`. In `frame.html`, the `body.desktop` style replaces the bezel with a rounded window frame and a drop shadow.
- [ ] **Step 4: Verify.** Run `tool/store_screenshots/capture.sh macos && node tool/store_screenshots/render.mjs`. Expect 12 files (6 scenes × en, ko) under `fastlane/screenshots/mac/`, each 2880×1800 (`sips -g pixelWidth -g pixelHeight`). Then run `fastlane mac metadata`; the images should appear on the macOS version in App Store Connect.
- [ ] **Step 5: Commit** `feat(store): capture and frame Mac App Store screenshots`.

### Task 9: Docs and end-to-end check

**Files:**
- Modify: `CLAUDE.md` (intro line, Commands: `flutter run -d macos`, the `fastlane mac` lanes, Swift test command, store listing), `README.md` (platforms)

- [ ] **Step 1: Update the docs.** Edit `CLAUDE.md` so that:
  - The intro reads "iOS, Android and macOS".
  - The PDF sentence says "PdfRenderer / PDFKit (iOS, macOS)".
  - A "macOS release (Mac App Store)" block lists the four lanes and notes the universal-purchase record.
  - The Swift test command appears under Commands.
- [ ] **Step 2: Run** `dart format . && flutter analyze && flutter test` and the Swift tests → 0 issues, all tests pass.
- [ ] **Step 3: Run the manual QA on a Release build** (`flutter build macos --release`, then open `build/macos/Build/Products/Release/Folio.app`):
  - Open a document with ⌘O.
  - Use Finder "Open With" on a cold start and on a warm start.
  - Drop a document on the Dock icon.
  - Open a 12 MB file and expect the too-large message.
  - Open an HTML file and expect reader mode.
  - Open a PDF and check zoom.
  - Check that remote images make no request while the setting is off (Little Snitch or `nettop -p Folio`), and load once it is on.
  - Check that an `https` link opens the default browser.
  - Resize the text with a trackpad pinch.
  - Check dark mode.
  - Shrink the window to its minimum size.
  - Set the system text size to large.
  - Check the Korean menu labels.
- [ ] **Step 4: Commit** `docs: document the macOS target and release lanes`.
