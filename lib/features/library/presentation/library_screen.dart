import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/data/incoming_files.dart';
import 'package:mdviewer/features/library/domain/recent_file.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:mdviewer/features/settings/presentation/settings_screen.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/presentation/document_failure_view.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_viewer_screen.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Home screen: open a file, or reopen a recent one.
class LibraryScreen extends ConsumerWidget {
  const new({super.key});

  Future<void> _pickAndOpen(BuildContext context, WidgetRef ref) async {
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
    await importAndOpen(ref, navigator, source);
    await picker.clearTemporaryFiles();
  }

  /// Copies [source] into app storage, then shows the stored copy, or the
  /// reason the file could not be imported.
  static Future<void> importAndOpen(
    WidgetRef ref,
    NavigatorState navigator,
    DocumentSource source,
  ) async {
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
    navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  /// The screen that can show [source]: pages for a PDF, parsed Markdown for
  /// everything else.
  static Widget _viewerFor(DocumentSource source) =>
      isPdfDocumentName(source.name)
      ? PdfViewerScreen(source: source)
      : ViewerScreen(source: source);

  void _openIncoming(BuildContext context, WidgetRef ref, IncomingFile file) {
    // A hand-over replaces whatever is open: back returns to the library, and
    // viewers left underneath do not keep their documents in memory.
    final navigator = Navigator.of(context)..popUntil((route) => route.isFirst);
    switch (file) {
      case IncomingDocument(:final source):
        unawaited(importAndOpen(ref, navigator, source));
      case IncomingRejected(:final name, :final failure):
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => DocumentFailureScreen(name: name, failure: failure),
          ),
        );
    }
  }

  void _openRecent(BuildContext context, WidgetRef ref, RecentFile file) {
    final path = ref.read(recentsRepositoryProvider).pathOf(file);
    unawaited(ref.read(recentsProvider.notifier).touch(file));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _viewerFor((path: path, name: file.name)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final recents = ref.watch(recentsProvider);
    // This screen is the root route, so it is always there to receive files
    // from "Open with" and the share sheet.
    ref.listen(incomingFileProvider, (_, next) {
      if (next case AsyncData(:final value)) _openIncoming(context, ref, value);
    });
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settings,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: switch (recents) {
        AsyncData(:final value) when value.isNotEmpty => ListView.builder(
          // Leaves room for the floating button below the last row.
          padding: const EdgeInsets.only(bottom: 96),
          itemCount: value.length,
          itemBuilder: (context, index) {
            final file = value[index];
            return _RecentTile(
              file: file,
              onOpen: () => _openRecent(context, ref, file),
              onRemove: () => ref.read(recentsProvider.notifier).remove(file),
            );
          },
        ),
        AsyncLoading() => const Center(child: CircularProgressIndicator()),
        _ => Center(child: Text(l10n.libraryEmpty)),
      },
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _pickAndOpen(context, ref),
        icon: const Icon(Icons.folder_open),
        label: Text(l10n.openFile),
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  const new({required this.file, required this.onOpen, required this.onRemove});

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
        leading: const Icon(Icons.description_outlined),
        title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('$date · ${formatFileSize(file.sizeBytes)}'),
        // Swiping is invisible to screen readers and hard to discover; the
        // button does the same.
        trailing: IconButton(
          icon: const Icon(Icons.close),
          tooltip: AppLocalizations.of(context).removeRecent,
          onPressed: onRemove,
        ),
        onTap: onOpen,
      ),
    );
  }
}
