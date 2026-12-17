# Folio - MD & PDF Viewer

A document viewer for iOS, Android and macOS, built with Flutter. It opens
Markdown (`.md`, `.markdown`), plain text (`.txt`), HTML (`.html`, `.htm`) and
PDF files up to 10 MB and does nothing else: no editing, accounts, sync, ads
or analytics.

- GitHub Flavored Markdown: tables, task lists, strikethrough, autolinks
- Syntax-highlighted code blocks with a copy button, selectable text
- Table of contents, in-document search with previous/next
- HTML files open in a reader mode: converted to the same model as Markdown
  and rendered natively, with scripts, styles and forms dropped
- PDFs render as page images with the renderer the OS ships (no text search
  or selection), with pinch zoom and go-to-page. On iOS and macOS a zoomed
  page gets a sharp render of its visible region
- Recent files (last 20), kept as private copies inside the app
- Light, dark or system theme, text size by setting or pinch
- Opens files from the in-app picker, from "Open with" and from the share sheet
- macOS: localized menu bar with shortcuts (open, close, find, copy, select
  all, text size), remembered window frame
- English and Korean

The app's display name is **Folio**; the package and bundle ID still use
`mdviewer`.

## Requirements

| Tool        | Version                                       |
| ----------- | --------------------------------------------- |
| Flutter     | 3.50 stable (Dart 3.14)                       |
| Xcode       | recent enough for iOS 15 and macOS 12 targets |
| Android SDK | compile/target SDK 36, min SDK 24             |

## Run

```sh
flutter pub get
flutter run            # pick a simulator, emulator or device
flutter run -d macos   # the Mac app
```

## Build

```sh
flutter build apk --release                  # universal APK, about 60 MB
flutter build apk --release --split-per-abi  # one smaller APK per CPU type
flutter build appbundle --release            # for Google Play
flutter build ios --release                  # needs a signing team in Xcode
flutter build macos --release                # Folio.app, sandboxed
```

The bundle ID is `xyz.agle.mdviewer` on every platform.

## Release

Store uploads go through fastlane. Bump the build number in `pubspec.yaml`
first; the stores reject a reused one.

```sh
fastlane android status       # version codes on each Play track (read-only)
fastlane android internal     # signed AAB to Play internal testing
fastlane ios beta             # signed IPA to TestFlight
fastlane ios attach_build     # attach that build to the App Store version
fastlane mac beta             # signed pkg to TestFlight
fastlane mac attach_build     # attach that build to the Mac App Store version
```

Signing keys and API keys live outside git (`android/key.properties`,
`~/keys/`, `fastlane/.env`). `CLAUDE.md` lists the exact files.

Store listing text is committed in `fastlane/metadata/{ios,android,mac}/`.
Screenshots are generated, not committed:

```sh
tool/store_screenshots/capture.sh          # raw captures: iphone, ipad, android, macos
node tool/store_screenshots/render.mjs     # framed store images
fastlane ios metadata                      # App Store text + screenshots, no submit
fastlane mac metadata                      # Mac App Store text + screenshots
fastlane android metadata                  # Play text, screenshots, feature graphic
```

## Develop

```sh
dart run build_runner build --delete-conflicting-outputs  # after editing @riverpod code
flutter gen-l10n                                          # after editing lib/l10n/*.arb
dart format .
flutter analyze    # expected: No issues found
flutter test       # expected: All tests passed
```

Swift tests for the macOS native layer:

```sh
flutter build macos --debug && xcodebuild test -workspace macos/Runner.xcworkspace \
    -scheme Runner -destination 'platform=macOS'
```

Generated files (`*.g.dart`, `lib/l10n/app_localizations*.dart`) are
committed, so a fresh checkout analyzes and tests without a generation step.

The launcher icon sources and regeneration instructions are in
[`assets/icons/README.md`](assets/icons/README.md). Run
`dart run tool/generate_app_icons.dart` after updating those sources to refresh
the iOS and Android icons.

`CLAUDE.md` holds the architecture rules and conventions. Design specs and
implementation plans are in `docs/superpowers/`.

## Layout

```text
lib/
  core/                 result type, theme, preferences, menu intents,
                        link and image security policies
  features/
    viewer/             parse (background isolate) -> immutable model -> lazy rendering,
                        table of contents, search, HTML converter, PDF viewer
    library/            file picker, files from other apps, recent files, macOS menu bar
    settings/           theme, text size, remote images
android/app/src/main/kotlin/.../MainActivity.kt   receives files, renders PDF pages
ios/Runner/AppDelegate.swift                      receives files, renders PDF pages
macos/Runner/AppDelegate.swift                    receives files (Finder, Dock), renders PDF pages
test/                   mirrors lib/, fixtures in test/fixtures/, quality guards in test/quality/
integration_test/       store screenshot scenes
tool/                   icon generation, store screenshot capture and framing
fastlane/               release lanes and store listing text
```

## How a file gets opened

Every route ends in the same place: the file is copied into the app's own
storage, and the viewer reads that copy.

1. **In-app picker.** The system picker hands over a temporary copy. No
   storage permission is involved.
2. **"Open with" and share sheet.** Dart cannot read an Android `content://`
   URI or an iOS/macOS file URL handed over by the system, so a small native
   layer copies the file into the app's cache, enforcing the 10 MB limit while
   it copies, and passes the path to Dart over a platform channel.
3. **Import.** The copy is stored in application support under a name derived
   from its content, and listed first in the recent files.
4. **View.** Markdown, text and HTML are read and parsed in a background
   isolate. PDFs go to the native renderer over the `xyz.agle.mdviewer/pdf`
   channel, which returns page images.

### Trying the hand-over without another app

Android emulator, with a file already on the device:

```sh
adb push test/fixtures/gfm.md /sdcard/Download/gfm.md
adb shell content call --uri content://media --method scan_file --arg /sdcard/Download/gfm.md
adb shell content query --uri content://media/external/file \
    --projection _id --where "_display_name='gfm.md'"        # note the _id
adb shell am start -a android.intent.action.VIEW -t text/markdown \
    -d content://media/external/file/<id> --grant-read-uri-permission

# shared text
adb shell am start -a android.intent.action.SEND -t text/plain \
    --es android.intent.extra.TEXT 'Some **shared** text' -n xyz.agle.mdviewer/.MainActivity
```

iOS simulator, by placing a file where iOS itself would put it:

```sh
DATA=$(xcrun simctl get_app_container booted xyz.agle.mdviewer data)
mkdir -p "$DATA/Documents/Inbox" && cp test/fixtures/gfm.md "$DATA/Documents/Inbox/"
xcrun simctl openurl booted "file://$DATA/Documents/Inbox/gfm.md"
```

macOS: `open -a Folio test/fixtures/gfm.md`, or drop a file on the Dock icon.

## Security model

- No WebView anywhere. Raw HTML inside Markdown is shown as a code block,
  never rendered.
- An HTML file keeps only a whitelist of structural tags. Scripts, styles,
  embeds and forms are dropped with their content, and every attribute except
  `href`, `src`, `alt` and a list's `start` is discarded.
- Links open only for `http`, `https` and `mailto`, and only in the external
  browser. Every other scheme is blocked.
- Remote images are off by default. While off, no request is made at all.
  `data:` images are decoded in memory, raster types only.
- Relative image paths are normalized and refused if they leave the
  document's directory.
- Files over 10 MB are rejected before being read. Invalid UTF-8 is replaced,
  not fatal. Blocks nested deeper than 32 levels are shown as plain text.
- Android requests the `INTERNET` permission only. iOS requests none. macOS
  runs in the App Sandbox with user-selected read-only files and outgoing
  network only.
- The native layer accepts only files the system really handed over:
  `content://` URIs from other apps on Android, the Inbox copy or a
  security-scoped URL on iOS, URLs from `application(_:open:)` outside the
  app container on macOS.

## Known limitations

- **Relative images rarely display.** The OS grants access to the one file
  that was opened, not to the images next to it, so most relative images show
  a placeholder. Fixing this needs an "open folder" feature.
- SVG images are not supported and show a placeholder.
- Links inside the document (`#heading`) and to other Markdown files are
  blocked along with every other scheme-less link.
- Jumping from the table of contents or search is instant, not animated, and
  lands on the block that contains the target. A match deep inside a very
  long code block or list can be below the visible area.
- On Android the picker cannot filter by extension; it shows all files and the
  app checks the name afterwards.
- PDF pages are bitmaps: no text selection or search. On Android, zooming far
  in gets blurry; iOS and macOS re-render the visible region sharply. The
  10 MB limit applies to PDFs too, so large scans are rejected.
- There is no iOS Share Extension, so iOS receives files but not selected
  text.
