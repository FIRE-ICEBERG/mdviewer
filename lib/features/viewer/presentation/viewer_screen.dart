import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/presentation/document_view.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';
import 'package:path/path.dart' as p;

/// Shows one document: progress while it loads, then its content or the
/// reason it could not be opened.
class ViewerScreen extends ConsumerWidget {
  const new({required this.source, super.key});

  final DocumentSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = ref.watch(documentProvider(source));
    return Scaffold(
      appBar: AppBar(title: Text(source.name)),
      body: switch (document) {
        AsyncData(value: Ok(:final value)) => DocumentView(
          document: value,
          baseDir: p.dirname(source.path),
          // Wired to the setting in the settings phase; off is the safe value.
          allowRemoteImages: false,
        ),
        AsyncData(value: Err(:final failure)) => _FailureView(failure),
        AsyncError() => const _FailureView(FileUnreadable()),
        AsyncLoading() => const Center(child: CircularProgressIndicator()),
      },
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
