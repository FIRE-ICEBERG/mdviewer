import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/core/security/link_policy.dart';
import 'package:mdviewer/core/window_channel.dart';
import 'package:mdviewer/features/library/data/incoming_files.dart';
import 'package:mdviewer/features/library/domain/recent_file.dart';
import 'package:mdviewer/features/library/presentation/app_menu_bar.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:mdviewer/features/settings/presentation/settings_screen.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/presentation/document_failure_view.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_viewer_screen.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Home screen: open a file, or reopen a recent one.
class LibraryScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();

  /// Copies [source] into app storage, then shows the stored copy, or the
  /// reason the file could not be imported.
  ///
  /// The file is always imported; it is shown only if [stillWanted] (when
  /// given) still returns true once the import is done.
  static Future<void> importAndOpen(
    WidgetRef ref,
    NavigatorState navigator,
    DocumentSource source, {
    bool Function()? stillWanted,
  }) async {
    final result = await ref.read(recentsProvider.notifier).importFile(source);
    final screen = switch (result) {
      Ok(:final value) => _viewerFor((
        path: ref.read(recentsRepositoryProvider).pathOf(value),
        name: value.name,
      )),
      Err(:final failure) => DocumentFailureScreen(
        name: source.name,
        failure: failure,
      ),
    };
    if (!(stillWanted?.call() ?? true)) return;
    navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  /// The screen that can show [source]: pages for a PDF, parsed Markdown for
  /// everything else.
  static Widget _viewerFor(DocumentSource source) =>
      isPdfDocumentName(source.name)
      ? PdfViewerScreen(source: source)
      : ViewerScreen(source: source);
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  /// Whether the file picker is showing. The menu shortcut stays live while
  /// the panel is open, and a second press must not queue another panel.
  bool _picking = false;

  /// Counts the files meant to be shown (hand-overs and picks). An import that
  /// finishes after a newer one was started is kept but not shown, so files
  /// opened together leave only the last on screen.
  int _handOvers = 0;

  /// Shows the settings, unless they are already open.
  void _openSettings() {
    if (SettingsScreen.isOpen) return;
    Navigator.of(context).push(SettingsScreen.route());
  }

  Future<void> _openSupport() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final uri = safeLinkUri('https://agle.xyz/');
    if (uri == null) return;
    try {
      final opened = await ref.read(linkOpenerProvider)(uri);
      if (opened) return;
    } on PlatformException {
      // Reported below, like a failed link in a document.
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.linkOpenFailed)));
  }

  /// Close with no screen handling it: go back from a pushed screen, and
  /// close the window only from the library itself.
  Future<void> _closeOrGoBack() async {
    final navigator = Navigator.of(context);
    if (await navigator.maybePop()) return;
    await closeWindow();
  }

  Future<void> _pickAndOpen() async {
    if (_picking) return;
    _picking = true;
    try {
      await _pick();
    } finally {
      _picking = false;
    }
  }

  Future<void> _pick() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final picker = ref.read(documentPickerProvider);
    final DocumentSource? source;
    try {
      source = await picker.pick();
    } on PlatformException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorPickerFailed)));
      return;
    }
    if (source == null) return;
    // Like a hand-over, a pick replaces whatever is open (the menu shortcut
    // works from inside a viewer).
    navigator.popUntil((route) => route.isFirst);
    final mine = ++_handOvers;
    await LibraryScreen.importAndOpen(
      ref,
      navigator,
      source,
      stillWanted: () => mounted && mine == _handOvers,
    );
    await picker.clearTemporaryFiles();
  }

  void _openIncoming(IncomingFile file) {
    // A hand-over replaces whatever is open: back returns to the library, and
    // viewers left underneath do not keep their documents in memory.
    final navigator = Navigator.of(context)..popUntil((route) => route.isFirst);
    switch (file) {
      case IncomingDocument(:final source):
        final mine = ++_handOvers;
        unawaited(
          LibraryScreen.importAndOpen(
            ref,
            navigator,
            source,
            stillWanted: () => mounted && mine == _handOvers,
          ),
        );
      case IncomingRejected(:final name, :final failure):
        // Latest wins: an import still running must not cover this screen.
        _handOvers++;
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => DocumentFailureScreen(name: name, failure: failure),
          ),
        );
    }
  }

  void _openRecent(RecentFile file) {
    _handOvers++;
    final path = ref.read(recentsRepositoryProvider).pathOf(file);
    unawaited(ref.read(recentsProvider.notifier).touch(file));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LibraryScreen._viewerFor((path: path, name: file.name)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recents = ref.watch(recentsProvider);
    // This screen is the root route, so it is always there to receive files
    // from "Open with" and the share sheet.
    ref.listen(incomingFileProvider, (_, next) {
      if (next case AsyncData(:final value)) _openIncoming(value);
    });
    return AppMenuBar(
      onOpen: _pickAndOpen,
      onSettings: _openSettings,
      onSupport: _openSupport,
      onCloseFallback: _closeOrGoBack,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.auto_stories_outlined,
                color: Theme.of(context).colorScheme.primary,
                size: 22,
              ),
              const SizedBox(width: 10),
              Text(l10n.appTitle),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: l10n.settings,
              onPressed: _openSettings,
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: switch (recents) {
                AsyncData(:final value) => _LibraryBody(
                  files: value,
                  onOpen: _openRecent,
                  onRemove: (file) =>
                      ref.read(recentsProvider.notifier).remove(file),
                ),
                AsyncLoading() => const Center(
                  child: CircularProgressIndicator(),
                ),
                _ => _LibraryMessage(
                  icon: Icons.cloud_off_outlined,
                  title: l10n.libraryLoadError,
                  action: TextButton(
                    onPressed: () => ref.invalidate(recentsProvider),
                    child: Text(l10n.retry),
                  ),
                ),
              },
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 712),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _pickAndOpen,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.openFile),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  const new({
    required this.file,
    required this.onOpen,
    required this.onRemove,
    super.key,
  });

  final RecentFile file;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final date = MaterialLocalizations.of(context)
        .formatShortDate(file.openedAt.toLocal());
    return Dismissible(
      key: ValueKey(file.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: ColoredBox(
        color: colors.errorContainer,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Icon(
              Icons.delete_outline,
              color: colors.onErrorContainer,
              semanticLabel: AppLocalizations.of(context).removeRecent,
            ),
          ),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        leading: Container(
          width: 44,
          height: 52,
          decoration: BoxDecoration(
            color: isPdfDocumentName(file.name)
                ? colors.tertiaryContainer
                : colors.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Icon(
            isPdfDocumentName(file.name)
                ? Icons.picture_as_pdf_outlined
                : Icons.article_outlined,
            color: isPdfDocumentName(file.name)
                ? colors.onTertiaryContainer
                : colors.onPrimaryContainer,
          ),
        ),
        title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('$date · ${formatFileSize(file.sizeBytes)}'),
        // Swiping is invisible to screen readers and hard to discover; the
        // button does the same.
        trailing: IconButton(
          icon: const Icon(Icons.close_rounded, size: 18),
          tooltip: AppLocalizations.of(context).removeRecent,
          onPressed: onRemove,
        ),
        onTap: onOpen,
      ),
    );
  }
}

/// Search and filters are local to the library, never persisted to the index.
class _LibraryBody extends StatefulWidget {
  const new({
    required this.files,
    required this.onOpen,
    required this.onRemove,
  });

  final List<RecentFile> files;
  final ValueChanged<RecentFile> onOpen;
  final ValueChanged<RecentFile> onRemove;

  @override
  State<_LibraryBody> createState() => _LibraryBodyState();
}

enum _FileKind { all, markdown, pdf, text }

class _LibraryBodyState extends State<_LibraryBody> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  _FileKind _kind = _FileKind.all;

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
    _query.clear();
    _kind = _FileKind.all;
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  });

  bool _matches(RecentFile file) {
    final name = file.name.toLowerCase();
    return name.contains(_query.text.trim().toLowerCase()) &&
        switch (_kind) {
          _FileKind.all => true,
          _FileKind.markdown =>
            name.endsWith('.md') || name.endsWith('.markdown'),
          _FileKind.pdf => isPdfDocumentName(name),
          _FileKind.text => name.endsWith('.txt'),
        };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final filtered = widget.files.where(_matches).toList();
    final labels = {
      _FileKind.all: l10n.filterAll,
      _FileKind.markdown: l10n.filterMarkdown,
      _FileKind.pdf: l10n.filterPdf,
      _FileKind.text: l10n.filterText,
    };
    return CustomScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.libraryTitle, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  l10n.librarySubtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (widget.files.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  TextField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: l10n.librarySearch,
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: l10n.searchClose,
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(_query.clear),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in labels.entries)
                        FilterChip(
                          label: Text(entry.value),
                          selected: _kind == entry.key,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _kind = entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            l10n.recentDocuments,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ),
                      Text(
                        '${filtered.length}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (widget.files.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _LibraryMessage(
              icon: Icons.auto_stories_outlined,
              title: l10n.libraryEmpty,
              description: l10n.libraryEmptyHint,
              action: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.supportedFormats,
                  style: theme.textTheme.labelMedium,
                ),
              ),
            ),
          )
        else if (filtered.isEmpty)
          SliverToBoxAdapter(
            child: _LibraryMessage(
              icon: Icons.search_off_rounded,
              title: l10n.libraryNoResults,
              description: l10n.libraryNoResultsHint,
              action: TextButton(
                onPressed: _reset,
                child: Text(l10n.libraryResetFilters),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            sliver: SliverList.builder(
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final file = filtered[index];
                return _RecentTile(
                  key: ValueKey(file.id),
                  file: file,
                  onOpen: () => widget.onOpen(file),
                  onRemove: () => widget.onRemove(file),
                );
              },
              findChildIndexCallback: (key) {
                final index = filtered.indexWhere((f) => ValueKey(f.id) == key);
                return index < 0 ? null : index;
              },
            ),
          ),
      ],
    );
  }
}

class _LibraryMessage extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(32),
            ),
            child: Icon(icon, size: 44, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          if (description != null) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(
                description!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}
