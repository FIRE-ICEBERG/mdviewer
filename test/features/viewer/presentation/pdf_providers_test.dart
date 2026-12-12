import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const source = (path: '/recents/abc.pdf', name: 'scan.pdf');
  const channel = MethodChannel(pdfChannelName);

  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'open' => {
              'id': 9,
              'pageSizes': Float64List.fromList([612, 792]),
            },
            'render' => Uint8List.fromList([1]),
            _ => null,
          };
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  });

  test('closes the native document when the provider is disposed', () async {
    final container = ProviderContainer();

    final subscription = container.listen(
      pdfDocumentProvider(source).future,
      (_, _) {},
    );
    final result = await subscription.read();
    expect(result, isA<Ok<PdfDocument>>());

    container.dispose();
    await pumpEventQueue();

    expect(calls.map((call) => call.method), ['open', 'close']);
    expect(calls.last.arguments, {'id': 9});
  });

  test('rejects a non-PDF name without touching the channel', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final result = await container.read(
      pdfDocumentProvider((path: '/recents/a.md', name: 'a.md')).future,
    );

    expect((result as Err<PdfDocument>).failure, isA<UnsupportedFileType>());
    expect(calls, isEmpty);
  });

  test('pdfPage renders through the open document', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final bytes = await container
        .listen(
          pdfPageProvider((source: source, page: 0, width: 1080)).future,
          (_, _) {},
        )
        .read();

    expect(bytes, Uint8List.fromList([1]));
    expect(calls.map((call) => call.method), ['open', 'render']);
  });

  test('pdfPageDetail renders the region through the open document', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const region = Rect.fromLTRB(0, 0, 0.5, 0.5);

    await container
        .listen(
          pdfPageDetailProvider((
            source: source,
            page: 0,
            width: 4000,
            region: region,
          )).future,
          (_, _) {},
        )
        .read();

    expect(calls.map((call) => call.method), ['open', 'render']);
    expect((calls.last.arguments as Map<Object?, Object?>)['right'], 0.5);
  });

  test('a failing pdfPageDetail render is not retried', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'open' => {
              'id': 9,
              'pageSizes': Float64List.fromList([612, 792]),
            },
            'render' => throw PlatformException(code: 'render'),
            _ => null,
          };
        });
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final subscription = container.listen(
      pdfPageDetailProvider((
        source: source,
        page: 0,
        width: 4000,
        region: const Rect.fromLTRB(0, 0, 0.5, 0.5),
      )),
      (_, _) {},
    );
    // Riverpod's default retry starts after 200 ms.
    await Future<void>.delayed(const Duration(milliseconds: 600));

    expect(subscription.read().hasError, isTrue);
    expect(calls.where((call) => call.method == 'render'), hasLength(1));
  });

  group('zoom', () {
    late ProviderContainer container;
    late PdfZoom zoom;
    double read() => container.read(pdfZoomProvider(source));

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(pdfZoomProvider(source), (_, _) {});
      zoom = container.read(pdfZoomProvider(source).notifier);
    });

    test('steps by powers of 1.25 and clamps to [0.5, 3.0]', () {
      expect(read(), 1.0);
      zoom.apply(SizeStep.larger);
      expect(read(), 1.25);
      for (var i = 0; i < 10; i++) {
        zoom.apply(SizeStep.larger);
      }
      expect(read(), 3.0);
      for (var i = 0; i < 20; i++) {
        zoom.apply(SizeStep.smaller);
      }
      // 1.25^-3; one more step would fall below 0.5.
      expect(read(), closeTo(0.512, 1e-9));
      zoom.apply(SizeStep.actual);
      expect(read(), 1.0);
    });

    test('stepping back to where it started gives exactly 1.0', () {
      for (var steps = 1; steps <= PdfZoom.maxStep; steps++) {
        for (var i = 0; i < steps; i++) {
          zoom.apply(SizeStep.larger);
        }
        for (var i = 0; i < steps; i++) {
          zoom.apply(SizeStep.smaller);
        }
        expect(read(), 1.0, reason: 'after $steps steps up and down');
      }
      for (var i = 0; i < 3; i++) {
        zoom.apply(SizeStep.smaller);
      }
      for (var i = 0; i < 3; i++) {
        zoom.apply(SizeStep.larger);
      }
      expect(read(), 1.0);
    });

    test('steps do not run past the clamps', () {
      for (var i = 0; i < 10; i++) {
        zoom.apply(SizeStep.larger);
      }
      // Clamped at step 5, so five steps down are back at fit width.
      for (var i = 0; i < 5; i++) {
        zoom.apply(SizeStep.smaller);
      }
      expect(read(), 1.0);
      for (var i = 0; i < 10; i++) {
        zoom.apply(SizeStep.smaller);
      }
      for (var i = 0; i < 3; i++) {
        zoom.apply(SizeStep.larger);
      }
      expect(read(), 1.0);
    });
  });
}
