import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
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

  /// 1-based page shown in the app bar.
  ///
  /// ponytail: updated only by jumps, not by scrolling; wire it to the first
  /// visible item if readers miss that.
  int _page = 1;

  // Kept in a field: Actions notifies its dependents when the map changes.
  late final Map<Type, Action<Intent>> _actions = {
    CloseDocumentIntent: CallbackAction<CloseDocumentIntent>(
      onInvoke: (_) {
        Navigator.of(context).maybePop();
        return null;
      },
    ),
    ResizeIntent: CallbackAction<ResizeIntent>(
      onInvoke: (intent) {
        ref.read(pdfZoomProvider(widget.source).notifier).apply(intent.step);
        return null;
      },
    ),
  };

  Future<void> _askForPage(int pageCount) async {
    final l10n = AppLocalizations.of(context);
    // No TextEditingController: the dialog's exit transition outlives this
    // method, so a controller disposed here would still be in use.
    var entered = '';
    final page = await showDialog<int>(
      context: context,
      builder: (context) {
        final material = MaterialLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.pdfGoToPage),
          content: TextField(
            autofocus: true,
            keyboardType: TextInputType.number,
            onChanged: (value) => entered = value,
            onSubmitted: (value) => Navigator.pop(context, int.tryParse(value)),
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
        );
      },
    );
    if (page == null || !mounted) return;
    final target = page.clamp(1, pageCount);
    setState(() => _page = target);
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
                child: Text(
                  '$_page / ${document.pageCount}',
                  semanticsLabel: l10n.pdfPageLabel(_page, document.pageCount),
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
  });

  final DocumentSource source;
  final PdfDocument document;
  final BlockListController controller;

  /// Widest bitmap the native side is asked for, in pixels. Keeps the memory
  /// of a page at roughly one screenful even on very dense displays.
  static const int maxRenderWidth = 2048;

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
        final pages = SizedBox(
          key: const Key('pdf-pages'),
          width: pagesWidth,
          child: BlockList(
            itemCount: document.pageCount,
            controller: controller,
            padding: const EdgeInsets.all(8),
            itemBuilder: (context, index) => _PageItem(
              request: (source: source, page: index, width: width),
              size: document.pageSizes[index],
              pageCount: document.pageCount,
            ),
          ),
        );
        if (zoom > 1) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: pages,
          );
        }
        return Center(child: pages);
      },
    );
  }
}

class _PageItem extends ConsumerWidget {
  const new({
    required this.request,
    required this.size,
    required this.pageCount,
  });

  final PdfPageRequest request;
  final PdfPageSize size;
  final int pageCount;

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
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: AspectRatio(
          aspectRatio: size.width / size.height,
          // ponytail: pages are rendered at screen width, so zooming past ~2x
          // blurs; re-render at the zoomed scale if that matters.
          child: InteractiveViewer(
            maxScale: 4,
            child: ColoredBox(color: Colors.white, child: page),
          ),
        ),
      ),
    );
  }
}
