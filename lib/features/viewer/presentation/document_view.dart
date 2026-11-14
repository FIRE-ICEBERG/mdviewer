import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/security/link_policy.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/presentation/block_view.dart';
import 'package:mdviewer/features/viewer/presentation/markdown_style.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// The scrollable, selectable body of a parsed document.
///
/// Blocks are built lazily as they approach the viewport.
class DocumentView extends ConsumerWidget {
  const new({
    required this.document,
    required this.baseDir,
    required this.allowRemoteImages,
    super.key,
  });

  final ParsedDocument document;
  final String? baseDir;
  final bool allowRemoteImages;

  Future<void> _openLink(
    BuildContext context,
    WidgetRef ref,
    String? href,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    void report(String message) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

    final uri = safeLinkUri(href);
    if (uri == null) return report(l10n.linkBlocked);
    try {
      final opened = await ref.read(linkOpenerProvider)(uri);
      if (!opened) report(l10n.linkOpenFailed);
    } on PlatformException {
      report(l10n.linkOpenFailed);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final styleSheet = buildMarkdownStyleSheet(Theme.of(context));
    final blocks = document.blocks;
    final list = SelectionArea(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: blocks.length,
        itemBuilder: (context, index) => Padding(
          padding: EdgeInsets.only(bottom: styleSheet.blockSpacing ?? 0),
          child: BlockView(
            block: blocks[index],
            styleSheet: styleSheet,
            baseDir: baseDir,
            allowRemoteImages: allowRemoteImages,
            onTapLink: (href) => _openLink(context, ref, href),
          ),
        ),
      ),
    );
    // flutter_markdown_plus still builds a few SDK-bundled Material widgets
    // (table scrollbars). The bridge hands them the app theme. It is a
    // temporary migration utility, hence deprecated; remove it once the
    // package imports material_ui.
    // ignore: deprecated_member_use
    return MaterialUiCompatibilityBridge(child: list);
  }
}
