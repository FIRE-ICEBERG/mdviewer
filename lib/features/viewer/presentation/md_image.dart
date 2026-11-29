import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/security/image_policy.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Renders a Markdown or HTML image according to an [ImageDecision].
///
/// A blocked decision never creates an image provider, so no network request
/// or file read can happen for it.
class MdImage extends StatelessWidget {
  const new({required this.decision, this.alt, super.key});

  final ImageDecision decision;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Never decode wider than the screen, whatever the source resolution.
    final cacheWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round();
    Widget failed(BuildContext _, Object _, StackTrace? _) =>
        _ImagePlaceholder(label: l10n.imageUnavailable, alt: alt);

    return switch (decision) {
      RemoteImage(:final uri) => Image.network(
        uri.toString(),
        cacheWidth: cacheWidth,
        semanticLabel: alt,
        errorBuilder: failed,
      ),
      LocalImage(:final path) => Image.file(
        File(path),
        cacheWidth: cacheWidth,
        semanticLabel: alt,
        errorBuilder: failed,
      ),
      InlineImage(:final bytes) => Image.memory(
        bytes,
        cacheWidth: cacheWidth,
        semanticLabel: alt,
        errorBuilder: failed,
      ),
      ImageBlocked(reason: ImageBlockReason.remoteDisabled) =>
        _ImagePlaceholder(label: l10n.imageRemoteDisabled, alt: alt),
      ImageBlocked() => _ImagePlaceholder(label: l10n.imageBlocked, alt: alt),
    };
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const new({required this.label, required this.alt});

  final String label;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final alt = this.alt;
    return Semantics(
      label: alt == null || alt.isEmpty ? label : '$alt, $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.image_not_supported_outlined,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
