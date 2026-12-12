# MD Viewer app icon

The approved **A / Prism document** artwork was generated with Adobe Firefly
Image 5 on 2026-11-15. The master is an opaque 1024 × 1024 PNG.

- `app_icon.png`: approved, unchanged master for iOS and legacy Android icons.
- `adaptive_background.png`: navy/purple field sampled from the master.
- `app_icon_macos.png`: macOS master (824 px rounded square, transparent margin, soft shadow), made from `app_icon.png` with `swift tool/macos_icon/make_icon.swift assets/icons/app_icon.png assets/icons/app_icon_macos.png`.
- `adaptive_foreground.png`: document isolated on transparency, centered and
  scaled to fit Android's safe zone (about 49 × 64 dp within the 108 dp layer).
- `adaptive_monochrome.png`: transparent, single-color document with reading
  strokes for Android themed icons.

The adaptive sources already contain their safe-zone padding, so the generator
uses a zero foreground inset. Do not apply a second inset or bake platform
corner masks into these files.

Regenerate native resources from the repository root:

```sh
flutter pub get
dart run tool/generate_app_icons.dart
```

Configuration lives in `flutter_launcher_icons.yaml`. The generated native
resources are committed alongside the sources. These images are consumed by
the native launchers and need no Flutter runtime asset registration.

Use the wrapper above: it preserves unrelated Xcode build settings that
`flutter_launcher_icons` 0.14.4 would otherwise rewrite.

Original generation prompt:

> Premium app launcher icon for a Markdown and PDF reader. One sculptural
> frosted-glass document with a luminous folded upper-right corner and three
> broad recessed reading strokes. Rich turquoise-to-violet refraction, a small
> apricot highlight, deep indigo atmospheric background filling every edge.
> Restrained three-quarter perspective, polished beveled edges, soft local
> shadow. Centered compact silhouette within the middle 60% of the canvas,
> legible at 48px. Refined tactile 3D design, visually rich but uncluttered. One
> square artwork, opaque background, square outer corners. No text, letters,
> watermark, border, phone mockup or extra objects.
