import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/presentation/block_list.dart';
import 'package:mdviewer/features/viewer/presentation/document_view.dart';
import 'package:mdviewer/features/viewer/presentation/toc_drawer.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Shows one document: progress while it loads, then its content or the
/// reason it could not be opened. Hosts the table of contents and search.
class ViewerScreen extends ConsumerStatefulWidget {
  const new({required this.source, super.key});

  final DocumentSource source;

  @override
  ConsumerState<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends ConsumerState<ViewerScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _listController = BlockListController();
  final _searchField = TextEditingController();
  bool _searching = false;

  DocumentSearch get _search =>
      ref.read(documentSearchProvider(widget.source).notifier);

  @override
  void dispose() {
    _searchField.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _search.clear();
    _searchField.clear();
    setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = widget.source;
    final loaded = ref.watch(documentProvider(source));
    final document = switch (loaded) {
      AsyncData(value: Ok(:final value)) => value,
      _ => null,
    };

    // Follow the reader's position in the search results.
    ref.listen(
      documentSearchProvider(source).select((search) => search.current),
      (_, current) {
        if (current != null) _listController.jumpTo(current.blockIndex);
      },
    );

    return PopScope(
      // Back closes the search first, then leaves the screen.
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSearch();
      },
      child: Scaffold(
        key: _scaffoldKey,
        appBar: _searching
            ? AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: l10n.searchClose,
                  onPressed: _closeSearch,
                ),
                title: TextField(
                  controller: _searchField,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l10n.searchHint,
                    border: InputBorder.none,
                  ),
                  onChanged: _search.setQuery,
                  onSubmitted: (_) => _search.next(),
                ),
                actions: [
                  _SearchPosition(source: source),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_up),
                    tooltip: l10n.searchPrevious,
                    onPressed: _search.previous,
                  ),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down),
                    tooltip: l10n.searchNext,
                    onPressed: _search.next,
                  ),
                ],
              )
            : AppBar(
                title: Text(source.name),
                actions: [
                  if (document != null) ...[
                    IconButton(
                      icon: const Icon(Icons.search),
                      tooltip: l10n.searchInDocument,
                      onPressed: () => setState(() => _searching = true),
                    ),
                    IconButton(
                      icon: const Icon(Icons.toc),
                      tooltip: l10n.tableOfContents,
                      onPressed: () =>
                          _scaffoldKey.currentState?.openEndDrawer(),
                    ),
                  ],
                ],
              ),
        endDrawer: document == null
            ? null
            : TocDrawer(
                headings: document.headings,
                onSelected: (heading) {
                  _scaffoldKey.currentState?.closeEndDrawer();
                  _listController.jumpTo(heading.blockIndex);
                },
              ),
        body: switch (loaded) {
          AsyncData(value: Ok(:final value)) => DocumentView(
            source: source,
            document: value,
            controller: _listController,
            // Wired to the setting in the settings phase; off is the safe
            // value.
            allowRemoteImages: false,
          ),
          AsyncData(value: Err(:final failure)) => _FailureView(failure),
          AsyncError() => const _FailureView(FileUnreadable()),
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

/// "2/7" style counter. Watches only what it shows.
class _SearchPosition extends ConsumerWidget {
  const new({required this.source});

  final DocumentSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (query, current, total) = ref.watch(
      documentSearchProvider(source).select(
        (search) =>
            (search.query, search.currentIndex + 1, search.matches.length),
      ),
    );
    if (query.trim().isEmpty) return const SizedBox.shrink();
    return Semantics(
      label: AppLocalizations.of(context).searchPosition(current, total),
      excludeSemantics: true,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text('$current/$total'),
      ),
    );
  }
}

class _FailureView extends StatelessWidget {
  const new(this.failure);

  final AppFailure failure;

  static String _megabytes(int bytes) {
    final text = (bytes / (1024 * 1024)).toStringAsFixed(1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final message = switch (failure) {
      FileTooLarge(:final sizeBytes, :final limitBytes) =>
        l10n.errorFileTooLarge(_megabytes(sizeBytes), _megabytes(limitBytes)),
      FileUnreadable() => l10n.errorFileUnreadable,
      UnsupportedFileType() => l10n.errorUnsupportedType,
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              message,
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
