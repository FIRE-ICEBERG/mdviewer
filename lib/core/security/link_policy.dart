const _allowedSchemes = {'http', 'https', 'mailto'};

/// Returns the URI to open for a Markdown link, or null when the link must be
/// blocked.
///
/// Only `http`, `https` and `mailto` are allowed. Everything else, including
/// `javascript:`, `file:`, `intent:`, custom schemes and scheme-less relative
/// links, is rejected.
Uri? safeLinkUri(String? href) {
  if (href == null) return null;
  final uri = Uri.tryParse(href.trim());
  if (uri == null || !_allowedSchemes.contains(uri.scheme)) return null;
  final hasTarget = uri.scheme == 'mailto'
      ? uri.path.isNotEmpty
      : uri.host.isNotEmpty;
  return hasTarget ? uri : null;
}
