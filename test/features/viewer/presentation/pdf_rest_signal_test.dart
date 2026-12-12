import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_rest_signal.dart';

void main() {
  testWidgets('comes to rest one quiet period after it is made', (
    tester,
  ) async {
    final signal = PdfRestSignal();
    addTearDown(signal.dispose);
    expect(signal.atRest, isFalse);
    await tester.pump(PdfRestSignal.quiet);
    expect(signal.atRest, isTrue);
  });

  testWidgets('movement restarts the quiet period', (tester) async {
    final signal = PdfRestSignal();
    addTearDown(signal.dispose);
    var notified = 0;
    signal.addListener(() => notified++);

    await tester.pump(PdfRestSignal.quiet); // at rest: 1
    signal.moved(); // leaves rest: 2
    await tester.pump(const Duration(milliseconds: 150));
    signal.moved(); // still moving: no notification
    await tester.pump(const Duration(milliseconds: 150));
    expect(signal.atRest, isFalse);
    await tester.pump(const Duration(milliseconds: 50));
    expect(signal.atRest, isTrue); // at rest again: 3
    expect(notified, 3);
  });

  testWidgets('dispose stops the timer', (tester) async {
    PdfRestSignal().dispose();
    // Would notify a disposed notifier if the timer were still running.
    await tester.pump(PdfRestSignal.quiet);
  });
}
