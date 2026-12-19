import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/data/incoming_files.dart';
import 'package:mdviewer/features/library/data/recents_repository.dart';
import 'package:mdviewer/features/library/domain/recent_file.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:mdviewer/features/library/presentation/library_screen.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_providers.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_viewer_screen.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

void main() {
  const picked = (path: '/cache/notes.md', name: 'notes.md');

  late FakeRecentsRepository repository;
  late FakeDocumentPicker picker;
  late List<DocumentSource> loaded;

  Future<void> pumpLibrary(
    WidgetTester tester, {
    Future<DocumentSource?> Function()? pick,
    List<RecentFile> recents = const [],
    Result<StoredFile>? storeResult,
    Stream<IncomingFile>? incoming,
  }) async {
    repository = FakeRecentsRepository(
      initial: recents,
      storeResult: storeResult,
    );
    picker = FakeDocumentPicker(pick ?? () async => picked);
    loaded = [];
    await pumpApp(
      tester,
      const LibraryScreen(),
      recents: repository,
      incoming: incoming,
      overrides: [
        documentPickerProvider.overrideWithValue(picker),
        // Every document "loads" as a heading with its own file name.
        documentProvider.overrideWith((ref, source) async {
          loaded.add(source);
          return Ok(parseMarkdown('# Content of ${source.name}\n'));
        }),
        // Every PDF "opens" as a single page whose image never arrives; the
        // static placeholder lets pumpAndSettle settle.
        pdfDocumentProvider.overrideWith(
          (ref, source) async => Ok(
            PdfDocument(
              id: 1,
              pageSizes: const [(width: 612.0, height: 792.0)],
            ),
          ),
        ),
        pdfPageProvider.overrideWith(
          (ref, request) async => throw PlatformException(code: 'render'),
        ),
      ],
    );
    await tester.pumpAndSettle();
  }

  group('recent files', () {
    testWidgets('search and format filters combine without changing recents', (
      tester,
    ) async {
      await pumpLibrary(
        tester,
        recents: [
          recentFile(3, name: 'Guide.md'),
          recentFile(2, name: 'Guide.pdf'),
          recentFile(1, name: 'Notes.txt'),
        ],
      );
      await tester.enterText(find.byType(TextField), 'GUIDE');
      await tester.pumpAndSettle();
      expect(find.text('Guide.md'), findsOneWidget);
      expect(find.text('Guide.pdf'), findsOneWidget);
      expect(find.text('Notes.txt'), findsNothing);
      await tester.tap(find.widgetWithText(FilterChip, 'PDF'));
      await tester.pumpAndSettle();
      expect(find.text('Guide.md'), findsNothing);
      expect(find.text('Guide.pdf'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pumpAndSettle();
      expect(find.text('No matching documents'), findsOneWidget);
      await tester.ensureVisible(find.text('Reset filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset filters'));
      await tester.pumpAndSettle();
      expect(find.text('Guide.md'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(find.text('Notes.txt'), findsOneWidget);
      expect(repository.deleted, isEmpty);
    });

    testWidgets('an empty list says so', (tester) async {
      await pumpLibrary(tester);

      expect(find.text('No recent files'), findsOneWidget);
      expect(
        find.text('MD · TXT · HTML · PDF  /  Up to 10 MB'),
        findsOneWidget,
      );
    });

    testWidgets('are listed most recent first with date and size', (
      tester,
    ) async {
      await pumpLibrary(tester, recents: [recentFile(3), recentFile(1)]);

      expect(find.text('No recent files'), findsNothing);
      expect(
        tester.getTopLeft(find.text('file3.md')).dy,
        lessThan(tester.getTopLeft(find.text('file1.md')).dy),
      );
      expect(find.text('Nov 3, 2026 · 1.5 KB'), findsOneWidget);
    });

    testWidgets('tapping one opens its stored copy and moves it first', (
      tester,
    ) async {
      await pumpLibrary(tester, recents: [recentFile(3), recentFile(1)]);

      await tester.tap(find.text('file1.md'));
      await tester.pumpAndSettle();

      expect(find.byType(ViewerScreen), findsOneWidget);
      expect(loaded.single, (
        path: repository.pathOf(recentFile(1)),
        name: 'file1.md',
      ));
      expect(repository.saved.map((f) => f.id), [
        recentFile(1).id,
        recentFile(3).id,
      ]);
    });

    testWidgets('swiping one away removes it and deletes its copy', (
      tester,
    ) async {
      await pumpLibrary(tester, recents: [recentFile(3), recentFile(1)]);

      await tester.drag(find.text('file3.md'), const Offset(-600, 0));
      await tester.pumpAndSettle();

      expect(find.text('file3.md'), findsNothing);
      expect(find.text('file1.md'), findsOneWidget);
      expect(repository.deleted, [recentFile(3)]);
      expect(repository.saved, [recentFile(1)]);
    });

    testWidgets('a row can be removed without swiping', (tester) async {
      await pumpLibrary(tester, recents: [recentFile(3), recentFile(1)]);

      await tester.tap(find.byTooltip('Remove from recent files').first);
      await tester.pumpAndSettle();

      expect(find.text('file3.md'), findsNothing);
      expect(find.text('file1.md'), findsOneWidget);
      expect(repository.deleted, [recentFile(3)]);
    });

    testWidgets('rows are at least 48dp tall', (tester) async {
      await pumpLibrary(tester, recents: [recentFile(1)]);

      expect(
        tester.getSize(find.byType(ListTile)).height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('opening a file', () {
    testWidgets('imports the picked file and shows the stored copy', (
      tester,
    ) async {
      await pumpLibrary(tester);

      await tester.tap(find.text('Open file'));
      await tester.pumpAndSettle();

      expect(repository.stored, [picked]);
      expect(find.byType(ViewerScreen), findsOneWidget);
      expect(find.text('notes.md'), findsOneWidget);
      expect(
        find.textContaining('Content of notes.md', findRichText: true),
        findsOneWidget,
      );
      // The viewer reads the private copy, not the picker's temporary file.
      expect(loaded.single.path, startsWith('/recents/'));
    });

    testWidgets('adds the file to the recent list', (tester) async {
      await pumpLibrary(tester, recents: [recentFile(1)]);

      await tester.tap(find.text('Open file'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('notes.md')).dy,
        lessThan(tester.getTopLeft(find.text('file1.md')).dy),
      );
      expect(repository.saved.first.name, 'notes.md');
    });

    testWidgets('clears the picker temporary files afterwards', (tester) async {
      await pumpLibrary(tester);

      await tester.tap(find.text('Open file'));
      await tester.pumpAndSettle();

      expect(picker.cleared, 1);
    });

    testWidgets('a file that is too large shows why and is not listed', (
      tester,
    ) async {
      await pumpLibrary(
        tester,
        storeResult: const Err(
          FileTooLarge(
            sizeBytes: 12 * 1024 * 1024,
            limitBytes: 10 * 1024 * 1024,
          ),
        ),
      );

      await tester.tap(find.text('Open file'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'This file is too large to open (12 MB). The limit is 10 MB.',
        ),
        findsOneWidget,
      );
      expect(find.text('notes.md'), findsOneWidget);
      expect(find.byType(ViewerScreen), findsNothing);
      expect(repository.saved, isEmpty);
      expect(picker.cleared, 1);
    });

    testWidgets('an unsupported file shows why', (tester) async {
      await pumpLibrary(
        tester,
        pick: () async => (path: '/cache/a.docx', name: 'a.docx'),
        storeResult: const Err(UnsupportedFileType()),
      );

      await tester.tap(find.text('Open file'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Only .md, .markdown, .txt, .html, .htm and .pdf files '
          'can be opened.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a picked PDF opens in the PDF viewer', (tester) async {
      await pumpLibrary(
        tester,
        pick: () async => (path: '/cache/scan.pdf', name: 'scan.pdf'),
      );

      await tester.tap(find.text('Open file'));
      await tester.pumpAndSettle();

      expect(find.byType(PdfViewerScreen), findsOneWidget);
      expect(find.byType(ViewerScreen), findsNothing);
      expect(find.text('scan.pdf'), findsOneWidget);
    });

    testWidgets('cancelling the picker stays on the library', (tester) async {
      await pumpLibrary(tester, pick: () async => null);

      await tester.tap(find.text('Open file'));
      await tester.pumpAndSettle();

      expect(find.byType(ViewerScreen), findsNothing);
      expect(repository.stored, isEmpty);
    });

    testWidgets('a picker failure is reported', (tester) async {
      await pumpLibrary(
        tester,
        pick: () async => throw PlatformException(code: 'already_active'),
      );

      await tester.tap(find.text('Open file'));
      await tester.pump();

      expect(find.text('The file picker could not be opened.'), findsOneWidget);
      expect(find.byType(ViewerScreen), findsNothing);
    });
  });

  group('a file handed over by another app', () {
    const incomingSource = (path: '/cache/incoming/1', name: 'shared.md');

    testWidgets('is imported and shown', (tester) async {
      final incoming = StreamController<IncomingFile>();
      addTearDown(incoming.close);
      await pumpLibrary(tester, incoming: incoming.stream);

      incoming.add(const IncomingDocument(incomingSource));
      await tester.pumpAndSettle();

      expect(repository.stored, [incomingSource]);
      expect(find.byType(ViewerScreen), findsOneWidget);
      expect(find.text('shared.md'), findsOneWidget);
      expect(loaded.single.path, startsWith('/recents/'));
    });

    testWidgets(
      'several files handed over at once: all imported, only the last shown',
      (tester) async {
        final incoming = StreamController<IncomingFile>();
        addTearDown(incoming.close);
        await pumpLibrary(tester, incoming: incoming.stream);

        for (final n in ['one.md', 'two.md', 'three.md']) {
          incoming.add(IncomingDocument((path: '/cache/incoming/$n', name: n)));
        }
        await tester.pumpAndSettle();

        expect(repository.stored, hasLength(3));
        expect(find.byType(ViewerScreen), findsOneWidget);
        expect(find.text('three.md'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(ViewerScreen), findsNothing);
        expect(find.byType(LibraryScreen), findsOneWidget);
      },
    );

    testWidgets('a rejection after a slow import stays visible', (
      tester,
    ) async {
      final incoming = StreamController<IncomingFile>();
      addTearDown(incoming.close);
      await pumpLibrary(tester, incoming: incoming.stream);
      final gate = repository.storeGate = Completer<void>();

      incoming.add(const IncomingDocument(incomingSource));
      await tester.pump();
      incoming.add(
        const IncomingRejected(
          name: 'huge.md',
          failure: FileTooLarge(
            sizeBytes: 30 * 1024 * 1024,
            limitBytes: 10 * 1024 * 1024,
          ),
        ),
      );
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('huge.md'), findsOneWidget);
      expect(find.byType(ViewerScreen), findsNothing);
      expect(repository.stored, [incomingSource]);
    });

    testWidgets('opening a recent during a slow import is not covered', (
      tester,
    ) async {
      final incoming = StreamController<IncomingFile>();
      addTearDown(incoming.close);
      await pumpLibrary(
        tester,
        incoming: incoming.stream,
        recents: [recentFile(1)],
      );
      final gate = repository.storeGate = Completer<void>();

      incoming.add(const IncomingDocument(incomingSource));
      await tester.pump();
      await tester.tap(find.text('file1.md'));
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();

      expect(find.byType(ViewerScreen), findsOneWidget);
      expect(find.text('file1.md'), findsOneWidget);
      expect(find.text('shared.md'), findsNothing);
    });

    testWidgets('that was rejected by the platform shows the reason', (
      tester,
    ) async {
      final incoming = StreamController<IncomingFile>();
      addTearDown(incoming.close);
      await pumpLibrary(tester, incoming: incoming.stream);

      incoming.add(
        const IncomingRejected(
          name: 'huge.md',
          failure: FileTooLarge(
            sizeBytes: 30 * 1024 * 1024,
            limitBytes: 10 * 1024 * 1024,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('huge.md'), findsOneWidget);
      expect(
        find.text(
          'This file is too large to open (30 MB). The limit is 10 MB.',
        ),
        findsOneWidget,
      );
      expect(repository.stored, isEmpty);
    });

    testWidgets('opens again when the same file is handed over twice', (
      tester,
    ) async {
      final incoming = StreamController<IncomingFile>();
      addTearDown(incoming.close);
      await pumpLibrary(tester, incoming: incoming.stream);

      // Decoded the way native events are: a fresh object per hand-over.
      IncomingFile handOver() => parseIncomingFile({
        'path': incomingSource.path,
        'name': incomingSource.name,
      })!;

      incoming.add(handOver());
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(ViewerScreen), findsNothing);

      incoming.add(handOver());
      await tester.pumpAndSettle();

      expect(find.byType(ViewerScreen), findsOneWidget);
      expect(repository.stored, hasLength(2));
    });

    testWidgets('replaces a document that is already open', (tester) async {
      final incoming = StreamController<IncomingFile>();
      addTearDown(incoming.close);
      await pumpLibrary(
        tester,
        recents: [recentFile(1)],
        incoming: incoming.stream,
      );
      await tester.tap(find.text('file1.md'));
      await tester.pumpAndSettle();

      incoming.add(const IncomingDocument(incomingSource));
      await tester.pumpAndSettle();

      expect(find.text('shared.md'), findsOneWidget);
      expect(find.byType(ViewerScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(ViewerScreen), findsNothing);
      expect(find.byType(LibraryScreen), findsOneWidget);
    });
  });

  group('opening from the macOS menu', () {
    final macOS = TargetPlatformVariant.only(TargetPlatform.macOS);

    void mockMenuChannel(WidgetTester tester) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.menu,
        (_) async => null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.menu,
          null,
        ),
      );
    }

    void chooseOpen(WidgetTester tester) {
      final bar = tester.widget<PlatformMenuBar>(
        find.byType(PlatformMenuBar, skipOffstage: false),
      );
      final file = bar.menus.firstWhere((m) => m.label == 'File');
      (file as PlatformMenu).menus.first.onSelected!();
    }

    testWidgets('opening from the menu while a viewer is open replaces it', (
      tester,
    ) async {
      mockMenuChannel(tester);
      var picks = 0;
      await pumpLibrary(
        tester,
        pick: () async =>
            picks++ == 0 ? picked : (path: '/cache/other.md', name: 'other.md'),
      );
      await tester.tap(find.text('Open file'));
      await tester.pumpAndSettle();
      expect(find.text('Content of notes.md'), findsOneWidget);

      chooseOpen(tester);
      await tester.pumpAndSettle();

      expect(find.byType(ViewerScreen), findsOneWidget);
      expect(find.text('Content of other.md'), findsOneWidget);
      // Back goes straight to the library, not to the first viewer.
      Navigator.of(tester.element(find.byType(ViewerScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ViewerScreen), findsNothing);
      expect(find.byType(LibraryScreen), findsOneWidget);
    }, variant: macOS);

    testWidgets('a second open while the picker is showing is ignored', (
      tester,
    ) async {
      mockMenuChannel(tester);
      final gate = Completer<DocumentSource?>();
      var picks = 0;
      await pumpLibrary(
        tester,
        pick: () {
          picks++;
          return gate.future;
        },
      );

      chooseOpen(tester);
      chooseOpen(tester);
      await tester.pump();
      expect(picks, 1);

      gate.complete(null);
      await tester.pumpAndSettle();
      // Once the panel is closed, the next open works again.
      chooseOpen(tester);
      await tester.pump();
      expect(picks, 2);
    }, variant: macOS);
  });

  group('Recents notifier', () {
    testWidgets('importing a 21st file evicts the oldest and its copy', (
      tester,
    ) async {
      final full = [for (var n = 20; n >= 1; n--) recentFile(n)];
      await pumpLibrary(tester, recents: full);

      final result = await containerOf(tester)
          .read(recentsProvider.notifier)
          .importFile(picked);

      expect(result, isA<Ok<RecentFile>>());
      expect(repository.saved, hasLength(20));
      expect(repository.saved.first.name, 'notes.md');
      expect(repository.deleted, [recentFile(1)]);
    });

    testWidgets('the index is saved before evicted copies are deleted', (
      tester,
    ) async {
      final full = [for (var n = 20; n >= 1; n--) recentFile(n)];
      await pumpLibrary(tester, recents: full);
      repository.calls.clear();

      await containerOf(tester)
          .read(recentsProvider.notifier)
          .importFile(picked);

      // A crash between the two steps then leaves an orphan copy, which the
      // next launch cleans up, instead of an index entry without a file.
      expect(repository.calls, ['store', 'save', 'delete']);
    });

    testWidgets('an import waits for the list to finish loading', (
      tester,
    ) async {
      await pumpLibrary(tester);
      final gate = Completer<void>();
      repository
        ..loadGate = gate
        ..calls.clear();
      final container = containerOf(tester)..invalidate(recentsProvider);

      final importing = container
          .read(recentsProvider.notifier)
          .importFile(picked);
      await tester.pump();
      expect(repository.calls, ['load']);

      gate.complete();
      await importing;
      // Nothing was evicted, so the delete has nothing to do.
      expect(repository.calls, ['load', 'store', 'save', 'delete']);
    });

    testWidgets('a failed import leaves the list unchanged', (tester) async {
      await pumpLibrary(
        tester,
        recents: [recentFile(1)],
        storeResult: const Err(FileUnreadable()),
      );

      final result = await containerOf(tester)
          .read(recentsProvider.notifier)
          .importFile(picked);

      expect((result as Err<RecentFile>).failure, isA<FileUnreadable>());
      expect(repository.saved, [recentFile(1)]);
    });
  });
}
