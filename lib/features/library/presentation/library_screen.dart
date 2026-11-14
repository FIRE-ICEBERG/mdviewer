import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Home screen: entry point for opening files and browsing recent ones.
class LibraryScreen extends ConsumerWidget {
  const new({super.key});

  Future<void> _openFile(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    final DocumentSource? source;
    try {
      source = await ref.read(documentPickerProvider)();
    } on PlatformException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorPickerFailed)));
      return;
    }
    if (source == null) return;
    final picked = source;
    await navigator.push(
      MaterialPageRoute<void>(builder: (_) => ViewerScreen(source: picked)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: Center(child: Text(l10n.libraryEmpty)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openFile(context, ref),
        icon: const Icon(Icons.folder_open),
        label: Text(l10n.openFile),
      ),
    );
  }
}
