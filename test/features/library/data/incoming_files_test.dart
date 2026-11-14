import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/data/incoming_files.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';

class _FakeIncomingFiles implements IncomingFiles {
  new(this._initial, this._opened);

  final IncomingFile? _initial;
  final List<IncomingFile> _opened;

  @override
  Future<IncomingFile?> initialFile() async => _initial;

  @override
  Stream<IncomingFile> get opened => Stream.fromIterable(_opened);
}

void main() {
  group('parseIncomingFile', () {
    test('a copied file becomes a document to import', () {
      final file = parseIncomingFile({'path': '/cache/in/1', 'name': 'a.md'});

      expect(
        file,
        isA<IncomingDocument>().having((f) => f.source, 'source', (
          path: '/cache/in/1',
          name: 'a.md',
        )),
      );
    });

    test('a file over the limit is rejected with its size', () {
      final file = parseIncomingFile({
        'name': 'big.md',
        'tooLargeBytes': 20000000,
      });

      expect(
        file,
        isA<IncomingRejected>()
            .having((f) => f.name, 'name', 'big.md')
            .having(
              (f) => f.failure,
              'failure',
              isA<FileTooLarge>()
                  .having((f) => f.sizeBytes, 'sizeBytes', 20000000)
                  .having((f) => f.limitBytes, 'limit', maxDocumentBytes),
            ),
      );
    });

    test('a file over the limit with an unknown size has no size', () {
      final file = parseIncomingFile({'name': 'big.md', 'tooLargeBytes': null});

      expect(
        file,
        isA<IncomingRejected>().having(
          (f) => f.failure,
          'failure',
          isA<FileTooLarge>().having((f) => f.sizeBytes, 'sizeBytes', isNull),
        ),
      );
    });

    test('a file the platform could not read is rejected as unreadable', () {
      final file = parseIncomingFile({'name': 'locked.md', 'unreadable': true});

      expect(
        file,
        isA<IncomingRejected>().having(
          (f) => f.failure,
          'failure',
          isA<FileUnreadable>(),
        ),
      );
    });

    test('nothing, or a payload of the wrong shape, is ignored', () {
      expect(parseIncomingFile(null), isNull);
      expect(parseIncomingFile('a.md'), isNull);
      expect(parseIncomingFile(<Object?, Object?>{}), isNull);
      expect(parseIncomingFile({'path': 42, 'name': 7}), isNull);
    });
  });

  group('platform channel', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const methods = MethodChannel(IncomingFiles.channelName);
    const events = EventChannel('${IncomingFiles.channelName}/events');

    tearDown(() {
      messenger
        ..setMockMethodCallHandler(methods, null)
        ..setMockStreamHandler(events, null);
    });

    test('initialFile asks the platform for the launch file', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(methods, (call) async {
        calls.add(call.method);
        return {'path': '/cache/in/1', 'name': 'launch.md'};
      });

      final file = await const IncomingFiles().initialFile();

      expect(calls, ['getInitialFile']);
      expect((file! as IncomingDocument).source.name, 'launch.md');
    });

    test('initialFile is null when the app was launched normally', () async {
      messenger.setMockMethodCallHandler(methods, (call) async => null);

      expect(await const IncomingFiles().initialFile(), isNull);
    });

    test('opened decodes events and skips malformed ones', () async {
      messenger.setMockStreamHandler(
        events,
        MockStreamHandler.inline(
          onListen: (arguments, sink) {
            sink
              ..success({'path': '/cache/in/2', 'name': 'later.md'})
              ..success('garbage')
              ..success({'name': 'big.md', 'tooLargeBytes': 99999999})
              ..endOfStream();
          },
        ),
      );

      final files = await const IncomingFiles().opened.toList();

      expect(files, hasLength(2));
      expect(files[0], isA<IncomingDocument>());
      expect(files[1], isA<IncomingRejected>());
    });
  });

  group('incomingFileProvider', () {
    test('emits the launch file first, then files opened later', () async {
      const launch = IncomingDocument((path: '/c/1', name: 'launch.md'));
      const later = IncomingDocument((path: '/c/2', name: 'later.md'));
      final container = ProviderContainer.test(
        overrides: [
          incomingFilesProvider.overrideWithValue(
            _FakeIncomingFiles(launch, [later]),
          ),
        ],
      );
      final seen = <IncomingFile>[];
      container.listen(incomingFileProvider, (_, next) {
        if (next case AsyncData(:final value)) seen.add(value);
      });

      await pumpEventQueue();

      expect(seen, [launch, later]);
    });

    test('emits only later files when there is no launch file', () async {
      const later = IncomingDocument((path: '/c/2', name: 'later.md'));
      final container = ProviderContainer.test(
        overrides: [
          incomingFilesProvider.overrideWithValue(
            _FakeIncomingFiles(null, [later]),
          ),
        ],
      );
      final seen = <IncomingFile>[];
      container.listen(incomingFileProvider, (_, next) {
        if (next case AsyncData(:final value)) seen.add(value);
      });

      await pumpEventQueue();

      expect(seen, [later]);
    });
  });
}
