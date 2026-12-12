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

  test('zoom steps by 1.25 and clamps to [0.5, 3.0]', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final provider = pdfZoomProvider(source);
    container.listen(provider, (_, _) {});
    final zoom = container.read(provider.notifier);

    expect(container.read(provider), 1.0);
    zoom.apply(SizeStep.larger);
    expect(container.read(provider), 1.25);
    for (var i = 0; i < 10; i++) {
      zoom.apply(SizeStep.larger);
    }
    expect(container.read(provider), 3.0);
    for (var i = 0; i < 20; i++) {
      zoom.apply(SizeStep.smaller);
    }
    expect(container.read(provider), 0.5);
    zoom.apply(SizeStep.actual);
    expect(container.read(provider), 1.0);
  });
}
