import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/settings/presentation/settings_screen.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/presentation/block_list.dart';
import 'package:mdviewer/features/viewer/presentation/document_failure_view.dart';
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
  final _searchFocus = FocusNode();
  final _selectionFocus = FocusNode();
  final _selectionKey = GlobalKey<SelectionAreaState>();
  bool _searching = false;

  // Kept in a field: Actions notifies its dependents when the map changes.
  late final Map<Type, Action<Intent>> _actions = {
    FindIntent: CallbackAction<FindIntent>(
      onInvoke: (_) {
        _openSearch();
        return null;
      },
    ),
    CloseDocumentIntent: CallbackAction<CloseDocumentIntent>(
      onInvoke: (_) {
        if (_searching) {
          _closeSearch();
        } else {
          Navigator.of(context).maybePop();
        }
        return null;
      },
    ),
    // The primary focus is above the SelectionArea, so reach it by key.
    SelectAllTextIntent: CallbackAction<SelectAllTextIntent>(
      onInvoke: (_) {
        final region = _selectionKey.currentState?.selectableRegion;
        if (region == null) return null;
        // Focus the area so that a following Copy reaches its own action.
        _selectionFocus.requestFocus();
        region.selectAll(SelectionChangedCause.keyboard);
        return null;
      },
    ),
  };

  DocumentSearch get _search =>
      ref.read(documentSearchProvider(widget.source).notifier);

  @override
  void dispose() {
    _searchField.dispose();
    _searchFocus.dispose();
    _selectionFocus.dispose();
    super.dispose();
  }

  /// Steps through the matches and shows the current one, even when it is
  /// the same match as before because there is only one.
  void _step({required bool forward}) {
    forward ? _search.next() : _search.previous();
    final current = ref.read(documentSearchProvider(widget.source)).current;
    if (current != null) _listController.jumpTo(current.blockIndex);
  }

  void _openSearch() {
    if (ref.read(documentProvider(widget.source)).value
        is! Ok<ParsedDocument>) {
      return;
    }
    setState(() => _searching = true);
    // The screen's own Focus already holds the route's autofocus, so the
    // field cannot rely on `autofocus`.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searching) _searchFocus.requestFocus();
    });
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

    // The menu bar sends commands to the primary focus. A pushed route's
    // focus scope sits above this widget, so the Actions go above an
    // autofocused Focus: the primary focus is then always below them.
    return Actions(
      actions: _actions,
      child: Focus(
        autofocus: true,
        child: _buildScreen(l10n, source, document, loaded),
      ),
    );
  }

  Widget _buildScreen(
    AppLocalizations l10n,
    DocumentSource source,
    ParsedDocument? document,
    AsyncValue<Result<ParsedDocument>> loaded,
  ) {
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
                  focusNode: _searchFocus,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l10n.searchHint,
                    border: InputBorder.none,
                  ),
                  onChanged: _search.setQuery,
                  onSubmitted: (_) => _step(forward: true),
                ),
                actions: [
                  _SearchPosition(source: source),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_up),
                    tooltip: l10n.searchPrevious,
                    onPressed: () => _step(forward: false),
                  ),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down),
                    tooltip: l10n.searchNext,
                    onPressed: () => _step(forward: true),
                  ),
                ],
              )
            : AppBar(
                title: Text(
                  source.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  if (document != null) ...[
                    IconButton(
                      icon: const Icon(Icons.search),
                      tooltip: l10n.searchInDocument,
                      onPressed: _openSearch,
                    ),
                    IconButton(
                      icon: const Icon(Icons.toc),
                      tooltip: l10n.tableOfContents,
                      onPressed: () =>
                          _scaffoldKey.currentState?.openEndDrawer(),
                    ),
                  ],
                  IconButton(
                    icon: const Icon(Icons.text_fields_rounded),
                    tooltip: l10n.viewerAppearance,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                  ),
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
            selectionKey: _selectionKey,
            selectionFocus: _selectionFocus,
          ),
          AsyncData(value: Err(:final failure)) => DocumentFailureView(failure),
          AsyncError() => const DocumentFailureView(FileUnreadable()),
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
