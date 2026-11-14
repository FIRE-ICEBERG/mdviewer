import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';

import '../../../helpers/pump_app.dart';

void main() {
  const source = (path: '/docs/notes.md', name: 'notes.md');

  Future<void> pumpViewer(
    WidgetTester tester,
    Future<Result<ParsedDocument>> Function() load,
  ) async {
    await pumpApp(
      tester,
      const ViewerScreen(source: source),
      overrides: [documentProvider(source).overrideWith((ref) => load())],
    );
    await tester.pump();
  }

  testWidgets('shows the file name and the rendered document', (tester) async {
    await pumpViewer(tester, () async => Ok(parseMarkdown('# Hello\n')));

    expect(find.text('notes.md'), findsOneWidget);
    expect(find.textContaining('Hello', findRichText: true), findsOneWidget);
  });

  testWidgets('shows progress while the document loads', (tester) async {
    final pending = Completer<Result<ParsedDocument>>();
    await pumpViewer(tester, () => pending.future);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('explains that a file is too large', (tester) async {
    await pumpViewer(
      tester,
      () async => const Err(
        FileTooLarge(
          sizeBytes: 11 * 1024 * 1024 + 512 * 1024,
          limitBytes: 10 * 1024 * 1024,
        ),
      ),
    );

    expect(
      find.text(
        'This file is too large to open (11.5 MB). The limit is 10 MB.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('explains that a file cannot be read', (tester) async {
    await pumpViewer(tester, () async => const Err(FileUnreadable()));

    expect(find.text('This file could not be read.'), findsOneWidget);
  });

  testWidgets('explains that a file type is unsupported', (tester) async {
    await pumpViewer(tester, () async => const Err(UnsupportedFileType()));

    expect(
      find.text('Only .md, .markdown and .txt files can be opened.'),
      findsOneWidget,
    );
  });

  testWidgets('an unexpected loading error shows the unreadable message', (
    tester,
  ) async {
    await pumpViewer(tester, () async => throw StateError('boom'));

    expect(find.text('This file could not be read.'), findsOneWidget);
  });

  group('documentProvider', () {
    test('rejects unsupported file names without reading them', () async {
      final container = ProviderContainer.test();

      final result = await container.read(
        documentProvider((path: '/missing/a.pdf', name: 'a.pdf')).future,
      );

      expect(
        (result as Err<ParsedDocument>).failure,
        isA<UnsupportedFileType>(),
      );
    });

    test('loads a supported file', () async {
      final container = ProviderContainer.test();

      final result = await container.read(
        documentProvider((path: 'test/fixtures/basic.md', name: 'basic.md'))
            .future,
      );

      expect(result, isA<Ok<ParsedDocument>>());
    });
  });
}
