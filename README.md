# MD Viewer

A Markdown viewer for iOS, Android and macOS, built with Flutter. It opens `.md`,
`.markdown`, `.txt` and `.pdf` files up to 10 MB and does nothing else: no
editing, accounts, sync, ads or analytics.

- GitHub Flavored Markdown: tables, task lists, strikethrough, autolinks
- Syntax-highlighted code blocks with a copy button, selectable text
- Table of contents, in-document search with previous/next
- Recent files (last 20), kept as private copies inside the app
- Light, dark or system theme, adjustable text size
- Opens files from the in-app picker, from "Open with" and from the share sheet
- PDFs render as page images with the renderer the OS ships (no text search
  or selection), with pinch zoom and go-to-page
- English and Korean

## Requirements

| Tool        | Version                                       |
| ----------- | --------------------------------------------- |
| Flutter     | 3.50 stable (Dart 3.14)                       |
| Xcode       | recent enough for an iOS 15 deployment target |
| Android SDK | compile/target SDK 36, min SDK 24             |

## Run

```sh
flutter pub get
flutter run            # pick a simulator, emulator or device
```

## Build

```sh
flutter build apk --release                  # universal APK, about 60 MB
flutter build apk --release --split-per-abi  # one smaller APK per CPU type
flutter build appbundle --release            # for Google Play
flutter build ios --release                  # needs a signing team in Xcode
flutter build macos --release                # Folio.app, sandboxed
```

The bundle ID is `xyz.agle.mdviewer`.
Set up signing before distributing.

## Develop

```sh
dart run build_runner build --delete-conflicting-outputs  # after editing @riverpod code
flutter gen-l10n                                          # after editing lib/l10n/*.arb
dart format .
flutter analyze    # expected: No issues found
flutter test       # expected: All tests passed
```

Generated files (`*.g.dart`, `lib/l10n/app_localizations*.dart`) are
committed, so a fresh checkout analyzes and tests without a generation step.

The launcher icon sources and regeneration instructions are in
[`assets/icons/README.md`](assets/icons/README.md). Run
`dart run tool/generate_app_icons.dart` after updating those sources to refresh
the iOS and Android icons.

`CLAUDE.md` holds the architecture rules and conventions.

## Layout

```
lib/
  core/                 result type, theme, link and image security policies
  features/
    viewer/             parse (background isolate) -> immutable model -> lazy rendering,
                        table of contents, search
    library/            file picker, files from other apps, recent files
    settings/           theme, text size, remote images
android/app/src/main/kotlin/.../MainActivity.kt   receives files on Android
ios/Runner/AppDelegate.swift                      receives files on iOS
macos/Runner/AppDelegate.swift                    receives files on macOS (Finder, Dock)
test/                   mirrors lib/, fixtures in test/fixtures/
```

## How a file gets opened

Every route ends in the same place: the file is copied into the app's own
storage, and the viewer reads that copy.

1. **In-app picker.** The system picker hands over a temporary copy. No
   storage permission is involved.
2. **"Open with" and share sheet.** Dart cannot read an Android `content://`
   URI or an iOS file URL handed over by the system, so a small native layer
   copies the file into the app's cache, enforcing the 10 MB limit while it
   copies, and passes the path to Dart over a platform channel.
3. **Import.** The copy is stored in application support under a name derived
   from its content, and listed first in the recent files.
4. **View.** A background isolate reads and parses the stored copy.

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

## Security model

- No WebView anywhere. Raw HTML in a document is shown as text, never rendered.
- Links open only for `http`, `https` and `mailto`, and only in the external
  browser. Every other scheme is blocked.
- Remote images are off by default. While off, no request is made at all.
- Relative image paths are normalized and refused if they leave the
  document's directory.
- Files over 10 MB are rejected before being read. Invalid UTF-8 is replaced,
  not fatal. Blocks nested deeper than 32 levels are shown as plain text.
- Android requests the `INTERNET` permission only. iOS requests none.
- The native layer accepts only files the system really handed over:
  `content://` URIs from other apps on Android, the Inbox copy or a
  security-scoped URL on iOS.

## Known limitations

- **Relative images rarely display.** iOS and Android grant access to the one
  file that was opened, not to the images next to it, so most relative images
  show a placeholder. Fixing this needs a "open folder" feature.
- SVG images are not supported and show a placeholder.
- Links inside the document (`#heading`) and to other Markdown files are
  blocked along with every other scheme-less link.
- Jumping from the table of contents or search is instant, not animated, and
  lands on the block that contains the target. A match deep inside a very
  long code block or list can be below the visible area.
- On Android the picker cannot filter by `.md`; it shows all files and the app
  checks the name afterwards.
- PDF pages are bitmaps rendered at screen width: no text selection or
  search, and zooming far in gets blurry. The 10 MB limit applies to PDFs
  too, so large scans are rejected.
- There is no iOS Share Extension, so iOS receives files but not selected
  text.
