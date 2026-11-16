import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/security/link_policy.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/presentation/block_list.dart';
import 'package:mdviewer/features/viewer/presentation/block_view.dart';
import 'package:mdviewer/features/viewer/presentation/markdown_style.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;

/// The scrollable, selectable body of a parsed document.
///
/// Blocks are built lazily as they approach the viewport.
class DocumentView extends ConsumerWidget {
  const new({
    required this.source,
    required this.document,
    this.controller,
    super.key,
  });

  /// Where [document] came from. Relative images resolve against its
  /// directory, and search results are looked up by it.
  final DocumentSource source;
  final ParsedDocument document;

  /// Jumps the view to a block, for the table of contents and search.
  final BlockListController? controller;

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
    // Each setting is watched on its own, so changing the theme does not
    // rebuild the document.
    final fontScale = ref.watch(
      settingsProvider.select((settings) => settings.fontScale),
    );
    final allowRemoteImages = ref.watch(
      settingsProvider.select((settings) => settings.allowRemoteImages),
    );
    final styleSheet = buildMarkdownStyleSheet(
      Theme.of(context),
      fontScale: fontScale,
    );
    final baseDir = p.dirname(source.path);
    final blocks = document.blocks;
    final list = SelectionArea(
      child: BlockList(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 48),
        itemCount: blocks.length,
        itemBuilder: (context, index) => _BlockItem(
          source: source,
          index: index,
          block: blocks[index],
          styleSheet: styleSheet,
          baseDir: baseDir,
          allowRemoteImages: allowRemoteImages,
          onTapLink: (href) => _openLink(context, ref, href),
        ),
      ),
    );
    // flutter_markdown_plus still builds a few SDK-bundled Material widgets
    // (table scrollbars). The bridge hands them the app theme. It is a
    // temporary migration utility, hence deprecated; remove it once the
    // package imports material_ui.
    // ignore: deprecated_member_use
    return MaterialUiCompatibilityBridge(
      child: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: list,
          ),
        ),
      ),
    );
  }
}

/// One block plus the spacing below it. Watches only its own slice of the
/// search state, so stepping through matches rebuilds two blocks, not all.
class _BlockItem extends ConsumerWidget {
  const new({
    required this.source,
    required this.index,
    required this.block,
    required this.styleSheet,
    required this.baseDir,
    required this.allowRemoteImages,
    required this.onTapLink,
  });

  final DocumentSource source;
  final int index;
  final DocBlock block;
  final MarkdownStyleSheet styleSheet;
  final String baseDir;
  final bool allowRemoteImages;
  final ValueChanged<String?> onTapLink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highlights = ref.watch(
      documentSearchProvider(source)
          .select((search) => search.highlightsFor(index)),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: styleSheet.blockSpacing ?? 0),
      child: BlockView(
        block: block,
        highlights: highlights,
        styleSheet: styleSheet,
        baseDir: baseDir,
        allowRemoteImages: allowRemoteImages,
        onTapLink: onTapLink,
      ),
    );
  }
}
