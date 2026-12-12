import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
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
import 'package:mdviewer/features/viewer/presentation/pdf_rest_signal.dart';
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

  /// Tells the pages when scrolling and zooming have stopped, so they ask
  /// for a sharp layer only then.
  final _rest = PdfRestSignal();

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
    _rest.dispose();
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
    _rest.moved();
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
    _rest.moved();
  }

  bool _onScroll(ScrollNotification notification) {
    // A notification can arrive while the screen is being torn down.
    if (mounted &&
        (notification is ScrollStartNotification ||
            notification is ScrollUpdateNotification)) {
      _rest.moved();
    }
    return false;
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
        AsyncData(value: Ok(:final value)) =>
          NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: _PageList(
              source: source,
              document: value,
              controller: _listController,
              horizontal: _horizontal,
              rest: _rest,
              onPageChanged: (index) => _page.value = index + 1,
            ),
          ),
        AsyncData(value: Err(:final failure)) => DocumentFailureView(failure),
        AsyncError() => const DocumentFailureView(FileUnreadable()),
        AsyncLoading() => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _PageList extends ConsumerStatefulWidget {
  const new({
    required this.source,
    required this.document,
    required this.controller,
    required this.horizontal,
    required this.rest,
    required this.onPageChanged,
  });

  final DocumentSource source;
  final PdfDocument document;
  final BlockListController controller;
  final ScrollController horizontal;
  final PdfRestSignal rest;

  /// Called with the 0-based page that takes up most of the list.
  final ValueChanged<int> onPageChanged;

  /// Widest bitmap the native side is asked for, in pixels. Keeps the memory
  /// of a page at roughly one screenful even on very dense displays.
  static const int maxRenderWidth = pdfMaxRenderWidth;

  @override
  ConsumerState<_PageList> createState() => _PageListState();
}

class _PageListState extends ConsumerState<_PageList> {
  Size? _lastSize;

  /// A new window size moves every page, so it counts as movement.
  void _noteSize(Size size) {
    if (_lastSize == size) return;
    final first = _lastSize == null;
    _lastSize = size;
    if (first) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.rest.moved();
    });
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final document = widget.document;
    final zoom = ref.watch(pdfZoomProvider(source));
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        _noteSize(constraints.biggest);
        final pagesWidth = constraints.maxWidth * zoom;
        // Rendered no wider than the zoomed page, the same idea as the image
        // decode cap in md_image.dart, applied before any bytes cross the
        // channel.
        final width = (pagesWidth * dpr).round().clamp(
          1,
          _PageList.maxRenderWidth,
        );
        final detailWidth = pdfDetailPageWidth(pagesWidth, dpr);
        // One structure at every zoom: a different parent would rebuild the
        // list and lose its scroll position. Below fit width the pages are
        // centred and there is nothing to scroll sideways.
        return SingleChildScrollView(
          controller: widget.horizontal,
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
                  controller: widget.controller,
                  onCurrentItemChanged: widget.onPageChanged,
                  // Gaps scale with the zoom like the pages, so the whole
                  // list scales and the zoom can keep the reading position.
                  padding: EdgeInsets.all(8 * zoom),
                  itemBuilder: (context, index) => _PageItem(
                    request: (source: source, page: index, width: width),
                    detailWidth: detailWidth,
                    rest: widget.rest,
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

class _PageItem extends ConsumerStatefulWidget {
  const new({
    required this.request,
    required this.detailWidth,
    required this.rest,
    required this.size,
    required this.pageCount,
    required this.gap,
  });

  final PdfPageRequest request;

  /// Width in device pixels that the zoomed page wants (`pdf_detail.dart`).
  final int detailWidth;
  final PdfRestSignal rest;
  final PdfPageSize size;
  final int pageCount;

  /// Space above and below the page.
  final double gap;

  @override
  ConsumerState<_PageItem> createState() => _PageItemState();
}

class _PageItemState extends ConsumerState<_PageItem> {
  final GlobalKey _pageKey = GlobalKey();

  /// The region last asked for, at the width it was asked for.
  PdfDetailRequest? _detail;

  /// The last region that finished loading.
  ({PdfDetailRequest request, Uint8List bytes})? _shown;

  @override
  void initState() {
    super.initState();
    widget.rest.addListener(_onRest);
    // Built after the pages came to rest, e.g. a slow document open.
    if (widget.rest.atRest) _scheduleDetail();
  }

  @override
  void dispose() {
    widget.rest.removeListener(_onRest);
    super.dispose();
  }

  void _onRest() {
    if (widget.rest.atRest) _scheduleDetail();
  }

  void _scheduleDetail() {
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && widget.rest.atRest) _updateDetail();
      })
      // The rest signal fires from a timer, when nothing may be drawing: ask
      // for the frame that runs the callback.
      ..ensureVisualUpdate();
  }

  void _updateDetail() {
    final wanted = pdfWantsDetail(
      platform: defaultTargetPlatform,
      wantedWidth: widget.detailWidth,
      baseWidth: pdfBaseRenderWidth(widget.size, widget.request.width),
    );
    final region = wanted ? _visibleRegion() : null;
    final next = region == null
        ? null
        : (
            source: widget.request.source,
            page: widget.request.page,
            width: widget.detailWidth,
            region: region,
          );
    if (next == _detail) return;
    setState(() {
      _detail = next;
      if (next == null) _shown = null;
    });
  }

  /// The part of the page inside every scroller around it, in fractions of
  /// the page, or null when none of it shows.
  Rect? _visibleRegion() {
    final context = _pageKey.currentContext;
    if (context == null) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final page = box.localToGlobal(Offset.zero) & box.size;
    // The area every scroller around the page shows; pdfDetailRegion clips
    // it to the page after widening it by its margin.
    var visible = Rect.largest;
    // The list and the horizontal scroller.
    for (
      var scrollable = Scrollable.maybeOf(context);
      scrollable != null;
      scrollable = Scrollable.maybeOf(scrollable.context)
    ) {
      final viewport = scrollable.context.findRenderObject();
      if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
        return null;
      }
      visible = visible.intersect(
        viewport.localToGlobal(Offset.zero) & viewport.size,
      );
    }
    if (visible.isEmpty) return null;
    return pdfDetailRegion(page: page, visible: visible);
  }

  /// The sharp layer, or null. A layer is shown only at the width it was
  /// rendered for: after a zoom it would be the wrong size.
  Widget? _buildLayer() {
    final detail = _detail;
    if (detail == null || detail.width != widget.detailWidth) {
      _shown = null;
      return null;
    }
    final loaded = ref.watch(pdfPageDetailProvider(detail));
    if (loaded case AsyncData(:final value)) {
      _shown = (request: detail, bytes: value);
    }
    final shown = _shown;
    if (shown == null || shown.request.width != widget.detailWidth) {
      return null;
    }
    final region = shown.request.region;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        return Stack(
          children: [
            Positioned.fromRect(
              rect: Rect.fromLTWH(
                region.left * w,
                region.top * h,
                region.width * w,
                region.height * h,
              ),
              child: Image.memory(
                shown.bytes,
                key: const Key('pdf-detail'),
                fit: BoxFit.fill,
                gaplessPlayback: true,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rendered = ref.watch(pdfPageProvider(widget.request));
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
    final layer = _buildLayer();
    return Semantics(
      label: l10n.pdfPageLabel(widget.request.page + 1, widget.pageCount),
      image: true,
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: widget.gap),
        child: AspectRatio(
          key: _pageKey,
          aspectRatio: widget.size.width / widget.size.height,
          // The whole-page bitmap is capped at 2048 px (pdfMaxRenderWidth);
          // sharpness past that comes from the region layer above it
          // (pdf_detail.dart), on macOS and iOS. A pinch here still only
          // enlarges the bitmap.
          child: InteractiveViewer(
            maxScale: 4,
            child: ColoredBox(
              color: Colors.white,
              child: Stack(fit: StackFit.expand, children: [page, ?layer]),
            ),
          ),
        ),
      ),
    );
  }
}
