import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_detail_scheduler.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_providers.dart';

void main() {
  const source = (path: '/recents/abc.pdf', name: 'scan.pdf');

  PdfDetailRequest request(int page, [double bottom = 0.5]) => (
    source: source,
    page: page,
    width: 3000,
    region: Rect.fromLTRB(0, 0, 1, bottom),
  );

  late PdfDetailScheduler scheduler;
  final started = <PdfDetailRequest>[];
  final listeners = <PdfDetailRequest, void Function(AsyncValue<Uint8List>)>{};

  setUp(() {
    started.clear();
    listeners.clear();
    scheduler = PdfDetailScheduler((request, onChange) {
      started.add(request);
      listeners[request] = onChange;
      return () {};
    });
    addTearDown(scheduler.dispose);
  });

  Future<void> finish(PdfDetailRequest request) async {
    listeners[request]!(AsyncData(Uint8List.fromList([1])));
    await pumpEventQueue();
  }

  test(
    'a second request waits for the first, and obsolete ones never start',
    () async {
      scheduler
        ..want(0, request(0))
        ..want(1, request(1))
        ..want(2, request(2))
        ..want(1, request(1, 0.75)); // replaces page 1's earlier wish
      expect(started, [request(0)]);

      await finish(request(0));
      // The latest wish goes next; page 1's old one never starts.
      expect(started, [request(0), request(1, 0.75)]);

      await finish(request(1, 0.75));
      expect(started, [request(0), request(1, 0.75), request(2)]);
      expect(scheduler.layer(1)?.request, request(1, 0.75));
    },
  );

  test('a page that stops wanting while it renders gets no layer', () async {
    scheduler
      ..want(0, request(0))
      ..want(0, null);
    await finish(request(0));
    expect(scheduler.layer(0), isNull);
  });

  test('a failed render leaves no layer and is not repeated', () async {
    scheduler.want(0, request(0));
    listeners[request(0)]!(AsyncError(StateError('x'), StackTrace.empty));
    await pumpEventQueue();
    expect(scheduler.layer(0), isNull);
    expect(started, [request(0)]);
  });

  test('a render that is no longer the wish is dropped', () async {
    scheduler.want(0, request(0));
    await finish(request(0));
    expect(scheduler.layer(0)?.request, request(0));

    scheduler
      ..want(0, request(0, 0.75)) // goes in flight
      ..want(0, request(0)); // the page is content with its layer again
    await finish(request(0, 0.75));

    expect(scheduler.layer(0)?.request, request(0));
  });

  test('a stale render lets the newest wish start', () async {
    scheduler
      ..want(0, request(0))
      ..want(0, request(0, 0.75));
    expect(started, [request(0)]);
    await finish(request(0));
    expect(scheduler.layer(0), isNull);
    expect(started, [request(0), request(0, 0.75)]);
  });
}
