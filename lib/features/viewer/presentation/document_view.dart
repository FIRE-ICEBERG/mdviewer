import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show SelectedContent;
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
    this.selectionKey,
    this.selectionFocus,
    this.onSelectionChanged,
    super.key,
  });

  /// Where [document] came from. Relative images resolve against its
  /// directory, and search results are looked up by it.
  final DocumentSource source;
  final ParsedDocument document;

  /// Jumps the view to a block, for the table of contents and search.
  final BlockListController? controller;

  /// Lets the screen select all and copy, which menu commands ask for.
  final GlobalKey<SelectionAreaState>? selectionKey;
  final FocusNode? selectionFocus;

  /// Called when the selected text changes, see
  /// [SelectionArea.onSelectionChanged].
  final ValueChanged<SelectedContent?>? onSelectionChanged;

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
    final list = _PinchToResize(
      child: SelectionArea(
        key: selectionKey,
        focusNode: selectionFocus,
        onSelectionChanged: onSelectionChanged,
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

/// Two-finger pinch changes the reader's text size, so the document reflows
/// to the screen width instead of panning sideways. A trackpad pinch (macOS)
/// does the same through pan-zoom events, which carry a cumulative scale.
///
/// Pointers are tracked raw, outside the gesture arena: a scale recognizer
/// loses every pinch to the list's scroll drag and the selection drag, which
/// claim each finger at touch slop. One-finger drags still scroll.
// ponytail: the reading position is not anchored to the pinch focal point;
// keep the block under the fingers in view if the jump bothers readers.
class _PinchToResize extends ConsumerStatefulWidget {
  const new({required this.child});

  final Widget child;

  @override
  ConsumerState<_PinchToResize> createState() => _PinchToResizeState();
}

class _PinchToResizeState extends ConsumerState<_PinchToResize> {
  final Map<int, Offset> _pointers = {};
  double? _startSpan;
  double _startScale = 1;

  double get _span {
    final [a, b, ...] = _pointers.values.toList();
    return (a - b).distance;
  }

  void _down(PointerDownEvent event) {
    _pointers[event.pointer] = event.position;
    if (_pointers.length == 2) {
      _startSpan = _span;
      _startScale = ref.read(settingsProvider).fontScale;
    }
  }

  void _move(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.position;
    final startSpan = _startSpan;
    if (startSpan == null || startSpan == 0 || _pointers.length < 2) return;
    ref
        .read(settingsProvider.notifier)
        .setFontScale(_startScale * _span / startSpan);
  }

  void _up(PointerEvent event) {
    _pointers.remove(event.pointer);
    // Lifting one finger ends the pinch; the next two-finger touch starts a
    // fresh one from the size reached.
    if (_pointers.length < 2) _startSpan = null;
  }

  void _panZoomStart(PointerPanZoomStartEvent event) {
    _startScale = ref.read(settingsProvider).fontScale;
  }

  void _panZoomUpdate(PointerPanZoomUpdateEvent event) {
    // A two-finger trackpad scroll reports scale 1; only a pinch resizes.
    if (event.scale == 1) return;
    ref.read(settingsProvider.notifier).setFontScale(_startScale * event.scale);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerPanZoomStart: _panZoomStart,
    onPointerPanZoomUpdate: _panZoomUpdate,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: _up,
    child: widget.child,
  );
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
