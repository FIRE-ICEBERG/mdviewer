import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/settings/presentation/settings_screen.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/domain/plain_text.dart';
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

  /// Select All from this screen chose the whole document, and the reader
  /// has not changed the selection since. The selection area only holds
  /// the blocks built so far, so Copy then takes the text from the model.
  bool _wholeDocument = false;

  /// Select All and Copy for the whole document are a macOS habit (⌘A ⌘C).
  /// Elsewhere the selection area keeps its own actions, as it always had.
  static bool get _desktopSelection =>
      defaultTargetPlatform == TargetPlatform.macOS;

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
    // SelectionArea's own Select All and Copy are overridable: with the
    // area focused they look up the tree and find these first.
    if (_desktopSelection) ...{
      SelectAllTextIntent: CallbackAction<SelectAllTextIntent>(
        onInvoke: (_) {
          _selectAll();
          return null;
        },
      ),
      CopySelectionTextIntent: _CopyAction(this),
    },
  };

  /// Selects what the area has built and marks the whole document chosen.
  void _selectAll() {
    // The primary focus may be above the SelectionArea, so reach it by key.
    final region = _selectionKey.currentState?.selectableRegion;
    if (region == null) return;
    // Focus the area so that the keyboard extends this selection.
    _selectionFocus.requestFocus();
    // Reports the change to onSelectionChanged before it returns.
    region.selectAll(SelectionChangedCause.keyboard);
    _wholeDocument = true;
  }

  /// The text Copy takes when the whole document is selected, else null.
  String? get _wholeDocumentText {
    if (!_wholeDocument) return null;
    return switch (ref.read(documentProvider(widget.source)).value) {
      Ok(:final value) => documentPlainText(value),
      _ => null,
    };
  }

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
                    onPressed: () =>
                        Navigator.of(context).push(SettingsScreen.route()),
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
            onSelectionChanged: _desktopSelection
                ? (_) => _wholeDocument = false
                : null,
          ),
          AsyncData(value: Err(:final failure)) => DocumentFailureView(failure),
          AsyncError() => const DocumentFailureView(FileUnreadable()),
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

/// Copies the whole document after this screen's Select All, otherwise
/// what the selection area holds.
class _CopyAction extends Action<CopySelectionTextIntent> {
  new(this._screen);

  final _ViewerScreenState _screen;

  // When the area is focused, it reached this action as an override and
  // [callingAction] is its own copy. Reached from the screen's focus, there
  // is no selection to copy unless the whole document is chosen.
  @override
  bool isEnabled(CopySelectionTextIntent intent) =>
      _screen._wholeDocument || callingAction != null;

  @override
  Object? invoke(CopySelectionTextIntent intent) {
    final text = _screen._wholeDocumentText;
    if (text != null) {
      unawaited(Clipboard.setData(ClipboardData(text: text)));
      return null;
    }
    return callingAction?.invoke(intent);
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
