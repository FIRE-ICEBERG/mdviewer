import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:mdviewer/features/library/presentation/library_screen.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/document_source.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';

import '../../../helpers/pump_app.dart';

void main() {
  const picked = (path: '/cache/notes.md', name: 'notes.md');

  Future<void> pumpLibrary(
    WidgetTester tester,
    Future<DocumentSource?> Function() pick,
  ) => pumpApp(
    tester,
    const LibraryScreen(),
    overrides: [
      documentPickerProvider.overrideWithValue(pick),
      documentProvider(picked)
          .overrideWith((ref) async => Ok(parseMarkdown('# Picked\n'))),
    ],
  );

  testWidgets('opening a picked file shows it in the viewer', (tester) async {
    await pumpLibrary(tester, () async => picked);

    await tester.tap(find.text('Open file'));
    await tester.pumpAndSettle();

    expect(find.byType(ViewerScreen), findsOneWidget);
    expect(find.text('notes.md'), findsOneWidget);
    expect(find.textContaining('Picked', findRichText: true), findsOneWidget);
  });

  testWidgets('cancelling the picker stays on the library', (tester) async {
    await pumpLibrary(tester, () async => null);

    await tester.tap(find.text('Open file'));
    await tester.pumpAndSettle();

    expect(find.byType(ViewerScreen), findsNothing);
  });

  testWidgets('a picker failure is reported', (tester) async {
    await pumpLibrary(
      tester,
      () async => throw PlatformException(code: 'already_active'),
    );

    await tester.tap(find.text('Open file'));
    await tester.pump();

    expect(find.text('The file picker could not be opened.'), findsOneWidget);
    expect(find.byType(ViewerScreen), findsNothing);
  });
}
