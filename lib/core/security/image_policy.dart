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

  /// Scheme or source the viewer never loads (`file:`, `data:`, ...).
  unsupported,
}

/// Decides how to load the image at [src].
///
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
