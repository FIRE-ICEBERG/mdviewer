# MD Viewer

Flutter Markdown viewer for iOS and Android. Bundle ID `com.example.mdviewer`.
Flutter 3.50 stable / Dart 3.14. Viewer only: no editing, sync, login, LaTeX,
Mermaid, PDF export, ads or analytics.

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
flutter run
```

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

- No WebView. Raw HTML is never rendered as HTML.
- Links: only `http`, `https`, `mailto`, opened in the external browser. The
  scheme check is a pure function in `lib/core/security/`.
- Relative images: normalize the path and block anything outside the document
  directory.
- Remote images: when the setting is off, no network request is made at all.
- Files over 10 MB are rejected before being read.
- Decode as UTF-8 with malformed bytes replaced; never crash on bad input.
- No storage permissions. Android requests `INTERNET` only.

## Code conventions

- Lints: `very_good_analysis` with strict casts, inference and raw types.
- No `dynamic`. Decode JSON as `Object?` and pattern-match.
- Errors are values: sealed result types, not thrown exceptions, across layer
  boundaries.
- Dart 3.14 constructor syntax: `const new({super.key});`.
- Every user-visible string goes through `AppLocalizations` (en, ko).
- Accessibility: semantic labels on icon-only controls, touch targets of at
  least 48dp, layouts that survive large system font scales.

## Tests

`test/` mirrors `lib/`. Fixtures live in `test/fixtures/`. Write the test
first and watch it fail before implementing.
