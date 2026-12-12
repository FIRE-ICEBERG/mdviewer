import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/domain/pdf_detail.dart';
import 'package:mdviewer/features/viewer/presentation/block_list.dart';
import 'package:mdviewer/features/viewer/presentation/document_failure_view.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Shows one PDF as a lazy vertical list of page images rendered natively.
///
/// Pages are bitmaps, so there is no text selection, search or outline here;
/// the app bar offers a page counter that jumps to a page instead.
class PdfViewerScreen extends ConsumerStatefulWidget {
  const new({required this.source, super.key});

  final DocumentSource source;

  @override
  ConsumerState<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends ConsumerState<PdfViewerScreen> {
  final _listController = BlockListController();
  final _horizontal = ScrollController();

  /// 1-based page shown in the app bar: the page that takes up most of the
  /// list. A notifier, so scrolling rebuilds the counter and not the pages.
  final _page = ValueNotifier<int>(1);

  // Kept in a field: Actions notifies its dependents when the map changes.
  late final Map<Type, Action<Intent>> _actions = {
    CloseDocumentIntent: CallbackAction<CloseDocumentIntent>(
      onInvoke: (_) {
        Navigator.of(context).maybePop();
        return null;
      },
    ),
    // Pages are bitmaps with no text to search; say so rather than ignore
    // the command.
    FindIntent: CallbackAction<FindIntent>(
      onInvoke: (_) {
        final message = AppLocalizations.of(context).pdfSearchUnavailable;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
        return null;
      },
    ),
    ResizeIntent: CallbackAction<ResizeIntent>(
      onInvoke: (intent) {
        _zoom(intent.step);
        return null;
      },
    ),
  };

  @override
  void dispose() {
    _page.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  /// Applies [step] and keeps the reader where they were: the same spot of
  /// the same page at the top, and the same column in the middle.
  void _zoom(SizeStep step) {
    final provider = pdfZoomProvider(widget.source);
    final before = ref.read(provider);
    ref.read(provider.notifier).apply(step);
    final after = ref.read(provider);
    if (after == before) return;
    final factor = after / before;
    // The list re-anchors on the page at the top and scales the offset into
    // it. Pages and their gaps scale with the zoom (see _PageList), so the
    // same spot of that page stays at the top.
    _listController.scaleOffset(factor);
    if (_horizontal.hasClients) {
      final position = _horizontal.position;
      stopScrolling(position);
      final width = position.viewportDimension;
      final middle = (position.pixels + width / 2) * factor - width / 2;
      // Corrected, not jumped, for the same reason as scaleOffset. Steps
      // pass through exactly 1.0, so a step that starts below fit width
      // ends at or below it, where there is nothing to scroll.
      position.correctPixels(
        middle.clamp(0, width * math.max(0, after - 1)).toDouble(),
      );
    }
  }

  Future<void> _askForPage(int pageCount) async {
    final l10n = AppLocalizations.of(context);
    // No TextEditingController: the dialog's exit transition outlives this
    // method, so a controller disposed here would still be in use.
    var entered = '';
    final page = await showDialog<int>(
      context: context,
      builder: (context) {
        final material = MaterialLocalizations.of(context);
        // The dialog is a route of its own, outside this screen's Actions.
        // Given them again, menu commands reach the pages behind it instead
        // of falling back to the Markdown text size.
        return Actions(
          actions: _actions,
          child: AlertDialog(
            title: Text(l10n.pdfGoToPage),
            content: TextField(
              autofocus: true,
              keyboardType: TextInputType.number,
              onChanged: (value) => entered = value,
              onSubmitted: (value) =>
                  Navigator.pop(context, int.tryParse(value)),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(material.cancelButtonLabel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, int.tryParse(entered)),
                child: Text(material.okButtonLabel),
              ),
            ],
          ),
        );
      },
    );
    if (page == null || !mounted) return;
    final target = page.clamp(1, pageCount);
    _page.value = target;
    _listController.jumpTo(target - 1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = widget.source;
    final loaded = ref.watch(pdfDocumentProvider(source));
    final document = switch (loaded) {
      AsyncData(value: Ok(:final value)) => value,
      _ => null,
    };
    // The menu bar sends commands to the primary focus. A pushed route's
    // focus scope sits above this widget, so the Actions go above an
    // autofocused Focus: the primary focus is then always below them.
    return Actions(
      actions: _actions,
      child: Focus(
        autofocus: true,
        child: _buildScreen(l10n, source, loaded, document),
      ),
    );
  }

  Widget _buildScreen(
    AppLocalizations l10n,
    DocumentSource source,
    AsyncValue<Result<PdfDocument>> loaded,
    PdfDocument? document,
  ) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      appBar: AppBar(
        title: Text(source.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (document != null)
            Tooltip(
              message: l10n.pdfGoToPage,
              child: TextButton(
                onPressed: () => _askForPage(document.pageCount),
                child: ValueListenableBuilder(
                  valueListenable: _page,
                  builder: (context, page, _) => Text(
                    '$page / ${document.pageCount}',
                    semanticsLabel: l10n.pdfPageLabel(page, document.pageCount),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: switch (loaded) {
        AsyncData(value: Ok(:final value)) => _PageList(
          source: source,
          document: value,
          controller: _listController,
          horizontal: _horizontal,
          onPageChanged: (index) => _page.value = index + 1,
        ),
        AsyncData(value: Err(:final failure)) => DocumentFailureView(failure),
        AsyncError() => const DocumentFailureView(FileUnreadable()),
        AsyncLoading() => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _PageList extends ConsumerWidget {
  const new({
    required this.source,
    required this.document,
    required this.controller,
    required this.horizontal,
    required this.onPageChanged,
  });

  final DocumentSource source;
  final PdfDocument document;
  final BlockListController controller;
  final ScrollController horizontal;

  /// Called with the 0-based page that takes up most of the list.
  final ValueChanged<int> onPageChanged;

  /// Widest bitmap the native side is asked for, in pixels. Keeps the memory
  /// of a page at roughly one screenful even on very dense displays.
  static const int maxRenderWidth = pdfMaxRenderWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zoom = ref.watch(pdfZoomProvider(source));
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final pagesWidth = constraints.maxWidth * zoom;
        // Rendered no wider than the zoomed page, the same idea as the image
        // decode cap in md_image.dart, applied before any bytes cross the
        // channel.
        final width = (pagesWidth * dpr).round().clamp(1, maxRenderWidth);
        // One structure at every zoom: a different parent would rebuild the
        // list and lose its scroll position. Below fit width the pages are
        // centred and there is nothing to scroll sideways.
        return SingleChildScrollView(
          controller: horizontal,
          scrollDirection: Axis.horizontal,
          physics: zoom > 1 ? null : const NeverScrollableScrollPhysics(),
          child: SizedBox(
            width: math.max(constraints.maxWidth, pagesWidth),
            child: Center(
              child: SizedBox(
                key: const Key('pdf-pages'),
                width: pagesWidth,
                child: BlockList(
                  itemCount: document.pageCount,
                  controller: controller,
                  onCurrentItemChanged: onPageChanged,
                  // Gaps scale with the zoom like the pages, so the whole
                  // list scales and the zoom can keep the reading position.
                  padding: EdgeInsets.all(8 * zoom),
                  itemBuilder: (context, index) => _PageItem(
                    request: (source: source, page: index, width: width),
                    size: document.pageSizes[index],
                    pageCount: document.pageCount,
                    gap: 4 * zoom,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PageItem extends ConsumerWidget {
  const new({
    required this.request,
    required this.size,
    required this.pageCount,
    required this.gap,
  });

  final PdfPageRequest request;
  final PdfPageSize size;
  final int pageCount;

  /// Space above and below the page.
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final rendered = ref.watch(pdfPageProvider(request));
    final page = switch (rendered) {
      AsyncData(:final value) => Image.memory(
        value,
        fit: BoxFit.fill,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
      ),
      AsyncError() => Center(
        child: Icon(
          Icons.error_outline,
          color: Theme.of(context).colorScheme.error,
        ),
      ),
      AsyncLoading() => const Center(child: CircularProgressIndicator()),
    };
    return Semantics(
      label: l10n.pdfPageLabel(request.page + 1, pageCount),
      image: true,
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: gap),
        child: AspectRatio(
          aspectRatio: size.width / size.height,
          // ponytail: pages are rendered at the zoomed width in device
          // pixels, capped at 2048 px (_PageList.maxRenderWidth). Below the
          // cap the zoom commands stay sharp. Past it they only enlarge the
          // bitmap and soften it: a 1280 pt window on a 2x display is
          // already past it at fit width. A pinch here enlarges the bitmap
          // as well. Render only the visible part of a page, at full
          // resolution, if readers need sharper text.
          child: InteractiveViewer(
            maxScale: 4,
            child: ColoredBox(color: Colors.white, child: page),
          ),
        ),
      ),
    );
  }
}
