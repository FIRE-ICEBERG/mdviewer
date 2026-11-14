import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Explains why a document could not be opened.
class DocumentFailureView extends StatelessWidget {
  const new(this.failure, {super.key});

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
      FileTooLarge(sizeBytes: null, :final limitBytes) =>
        l10n.errorFileTooLargeUnknownSize(_megabytes(limitBytes)),
      FileTooLarge(:final int sizeBytes, :final limitBytes) =>
        l10n.errorFileTooLarge(_megabytes(sizeBytes), _megabytes(limitBytes)),
      FileUnreadable() => l10n.errorFileUnreadable,
      UnsupportedFileType() => l10n.errorUnsupportedType,
      FileProtected() => l10n.errorFileProtected,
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

/// A full screen for a document that could not even be imported.
class DocumentFailureScreen extends StatelessWidget {
  const new({required this.name, required this.failure, super.key});

  final String name;
  final AppFailure failure;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(name)),
    body: DocumentFailureView(failure),
  );
}
