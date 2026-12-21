# MD Viewer

Flutter Markdown viewer for iOS, Android and macOS. Bundle ID `xyz.agle.mdviewer`.
Flutter 3.50 stable / Dart 3.14. Viewer only: no editing, sync, login, LaTeX,
Mermaid, PDF export, ads or analytics. PDF *viewing* is in scope: pages render
natively (PdfRenderer on Android, PDFKit on iOS and macOS) as images over the channel
`xyz.agle.mdviewer/pdf` (`pdf_document.dart`); no text extraction, no
WebView, and the native-channel rules below apply to it too. On iOS and macOS
a zoomed page also gets a sharp render of only its visible region
(`pdf_detail.dart`). `.html`/`.htm`
files open in a reader mode: `html_converter.dart` turns them into the same
node tree as Markdown, so they render natively.

## Language

- Code, comments, commit messages: English.
- Explanations to the user: Korean.

## Commands

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # Riverpod codegen
flutter gen-l10n                                           # after editing lib/l10n/*.arb
dart format .
flutter analyze                                            # must report 0 issues
flutter test                                               # must all pass
flutter run                 # add -d macos for the Mac app
```

Android release (Play):

```sh
fastlane android status     # version codes on each Play track (read-only)
fastlane android internal   # build signed AAB, upload to internal testing
fastlane android production validate_only:true   # dry run of the promotion below
fastlane android production # promote pubspec's build from internal to production
```

Bump the build number in `pubspec.yaml` first; Play rejects a reused version
code. `production` rebuilds nothing: it promotes the internal release whose
version code is pubspec's build number, with release notes from
`fastlane/metadata/android/<locale>/changelogs/<build>.txt` (required for every
locale). `rollout:0.2` stages it; `draft:true` leaves it unpublished, which is
all Play accepts until the app's first release has been sent from Play Console.

Secrets stay outside git: `android/key.properties` (upload keystore
`~/keys/mdviewer-upload.jks`) and the Play service-account key
`~/keys/play-service-account.json` (override with `PLAY_JSON_KEY`).

iOS release (TestFlight):

```sh
fastlane ios status   # latest TestFlight build number (read-only)
fastlane ios beta     # build signed IPA, upload to TestFlight
fastlane ios attach_build   # App Store version = pubspec version, attach that build
```

Auth is an App Store Connect API key with the Admin role (needed for cloud
signing): `~/keys/AuthKey_<ASC_KEY_ID>.p8`, with `ASC_KEY_ID` and
`ASC_ISSUER_ID` in the git-ignored `fastlane/.env`. Signing stays automatic.

macOS release (Mac App Store):

```sh
fastlane mac status         # latest TestFlight build number (read-only)
fastlane mac beta           # build signed pkg, upload to TestFlight
fastlane mac attach_build   # Mac App Store version = pubspec version, attach that build
fastlane mac metadata       # listing text + screenshots, no submit
```

Same App Store Connect API key as iOS. Add the macOS platform to the existing
app record first (universal purchase, same bundle ID). Minimum macOS is 12.0.
Local Release builds sign with Apple Development; `mac beta` re-signs for
distribution via automatic signing. Debug/Profile are ad-hoc. Swift tests:

```sh
flutter build macos --debug && xcodebuild test -workspace macos/Runner.xcworkspace -scheme Runner -destination 'platform=macOS'
```

Store listing (all stores, en + ko; Mac via `fastlane mac metadata` above):

```sh
tool/store_screenshots/capture.sh          # raw captures: iphone, ipad, android, macos
node tool/store_screenshots/render.mjs     # framed store images (headless Chrome)
fastlane ios metadata                      # App Store text + screenshots, no submit
fastlane android metadata                  # Play text, screenshots, feature graphic
```

Listing text lives in `fastlane/metadata/{ios,android,mac}/<locale>/` and is
committed. Screenshot scenes come from `integration_test/screenshots_test.dart`;
headlines are in `render.mjs`. Generated images are git-ignored.

Run format, analyze and test before every commit. Generated files (`*.g.dart`,
`lib/l10n/app_localizations*.dart`) are committed.

## Architecture

Feature-first: `lib/features/{viewer,library,settings}/` plus `lib/core/`.
Each feature splits into `data/`, `domain/`, `presentation/`, but a layer is
only created when it holds logic. No use-case classes, no interfaces with a
single implementation.

- State: Riverpod with code generation (`@riverpod`). No global singletons.
  `setState` only for widget-local ephemeral state.
- Watch narrowly: `ref.watch(provider.select(...))`. Prefer `const` widgets.
- Parsing output is an immutable model (`ParsedDocument`: block list + heading
  index) that knows nothing about widgets. Rendering reads it, never mutates it.
- File reading and parsing run off the main isolate (`Isolate.run`).
- The document renders as a lazy list of blocks, never one big `Column`.
- Changing font size must not re-parse.
- Dispose every controller, stream subscription and timer.

## Material

Import `package:material_ui/material_ui.dart`. Never import
`package:flutter/material.dart` (deprecated since Flutter 3.50). Localization
delegates come from material_ui's `GlobalMaterialLocalizations.delegates`, not
from the generated `AppLocalizations.localizationsDelegates`.

## Security invariants

- No WebView. Raw HTML is never rendered as HTML. HTML inside Markdown shows
  as a code block. An `.html` file goes through `html_converter.dart`, which
  keeps only a whitelist of structural tags, drops scripts, styles, embeds and
  forms with their content, and discards every attribute except `href`,
  `src`, `alt` and a list's `start`.
- Links: only `http`, `https`, `mailto`, opened in the external browser. The
  scheme check is a pure function in `lib/core/security/`.
- Relative images: normalize the path and block anything outside the document
  directory.
- Remote images: when the setting is off, no network request is made at all.
- `data:` images: raster MIME types only, decoded in memory.
- Files over 10 MB are rejected before being read.
- Decode as UTF-8 with malformed bytes replaced; never crash on bad input.
- No storage permissions. Android requests `INTERNET` only. macOS runs in the
  App Sandbox with user-selected read-only files and outgoing network only.

## Code conventions

- Lints: `very_good_analysis` with strict casts, inference and raw types.
- No `dynamic`. Decode JSON as `Object?` and pattern-match.
- Errors are values: sealed result types, not thrown exceptions, across layer
  boundaries.
- Dart 3.14 constructor syntax: `const new({super.key});`.
- Every user-visible string goes through `AppLocalizations` (en, ko).
- Accessibility: semantic labels on icon-only controls, touch targets of at
  least 48dp, layouts that survive large system font scales.

## Files from other apps

`MainActivity.kt` (Android) and `IncomingFilesPlugin` in `AppDelegate.swift`
(iOS, macOS) copy a handed-over document into the app cache and send Dart
`{path, name}`, `{name, tooLargeBytes}` or `{name, unreadable}` over the
channel `xyz.agle.mdviewer/incoming_files`. `incoming_files.dart` decodes
it. Rules for that native code:

- Enforce the 10 MB limit on the bytes actually copied, not on a reported size.
- Accept only what the system handed over: `content://` from another app on
  Android; the Documents/Inbox copy or a security-scoped URL on iOS.
  `IncomingFilesPlugin` in `macos/Runner/AppDelegate.swift` accepts URLs from
  `application(_:open:)` only, and rejects any file inside the app container.
- Never use a name supplied by the sender as a path.
- `MAX_BYTES` / `maxBytes` must match `maxDocumentBytes` in Dart.

Every way of opening a file goes through `LibraryScreen.importAndOpen`: copy
into application support first, then view the copy.

## Tests

`test/` mirrors `lib/`. Fixtures live in `test/fixtures/`. Write the test
first and watch it fail before implementing.

- Widget tests pump through `test/helpers/pump_app.dart`, which replaces
  preferences, the recents repository and the incoming-file stream with
  in-memory fakes. Real file I/O and isolates never complete under a widget
  test's fake clock; test them with plain `test()`.
- `test/quality/` guards decisions that live outside Dart: permissions,
  manifest and Info.plist keys, banned dependencies, accessibility guidelines.
- Read the diff after `dart fix --apply`; it has produced broken code here.

