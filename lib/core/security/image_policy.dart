import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// What the viewer is allowed to do with a Markdown image source.
sealed class ImageDecision {
  const new();
}

/// Load from the network.
final class RemoteImage extends ImageDecision {
  const new(this.uri);

  final Uri uri;
}

/// Load from a file inside the document directory.
final class LocalImage extends ImageDecision {
  const new(this.path);

  final String path;
}

/// Decode bytes embedded in a `data:` URI. Nothing is fetched.
final class InlineImage extends ImageDecision {
  const new(this.bytes);

  final Uint8List bytes;
}

/// Show a placeholder instead of loading anything.
final class ImageBlocked extends ImageDecision {
  const new(this.reason);

  final ImageBlockReason reason;
}

enum ImageBlockReason {
  /// Remote loading is turned off in settings.
  remoteDisabled,

  /// The path escapes the document directory.
  outsideDocument,

  /// Scheme or source the viewer never loads (`file:`, non-raster
  /// `data:`, ...).
  unsupported,
}

/// Decides how to load the image at [src].
///
/// `data:` URIs of raster image types decode in memory.
/// Remote images need [allowRemote]. Relative paths are resolved against
/// [baseDir] and rejected when they normalize to anything outside of it.
ImageDecision resolveImage(
  Uri src, {
  required String? baseDir,
  required bool allowRemote,
}) {
  if (src.isScheme('http') || src.isScheme('https')) {
    if (src.host.isEmpty) return const ImageBlocked(.unsupported);
    return allowRemote ? RemoteImage(src) : const ImageBlocked(.remoteDisabled);
  }
  if (src.isScheme('data')) return _inline(src);
  if (src.hasScheme || src.hasAuthority || baseDir == null) {
    return const ImageBlocked(.unsupported);
  }

  final String relative;
  try {
    relative = Uri.decodeComponent(src.path);
  } on FormatException {
    return const ImageBlocked(.unsupported);
  }
  // ponytail: lexical containment only. A symlink inside baseDir could still
  // point outside; resolve symlinks here if documents ever live in a directory
  // the app does not fully control.
  final resolved = p.normalize(p.join(baseDir, relative));
  return p.isWithin(baseDir, resolved)
      ? LocalImage(resolved)
      : const ImageBlocked(.outsideDocument);
}

/// Formats Flutter's image codecs decode. SVG and the rest stay blocked.
const _inlineMimeTypes = {
  'image/png',
  'image/jpeg',
  'image/jpg',
  'image/gif',
  'image/webp',
  'image/bmp',
};

/// No size limit of its own: the document holding it is capped already.
ImageDecision _inline(Uri src) {
  try {
    final data = src.data;
    if (data == null ||
        !_inlineMimeTypes.contains(data.mimeType.toLowerCase())) {
      return const ImageBlocked(.unsupported);
    }
    return InlineImage(data.contentAsBytes());
  } on FormatException {
    return const ImageBlocked(.unsupported);
  }
}
