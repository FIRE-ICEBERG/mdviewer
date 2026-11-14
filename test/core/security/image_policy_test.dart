import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/core/security/image_policy.dart';

void main() {
  const base = '/docs/project';

  ImageDecision resolve(
    String src, {
    String? baseDir = base,
    bool allowRemote = true,
  }) =>
      resolveImage(Uri.parse(src), baseDir: baseDir, allowRemote: allowRemote);

  group('remote images', () {
    test('https is allowed when remote loading is on', () {
      final decision = resolve('https://example.com/a.png');

      expect(decision, isA<RemoteImage>());
      expect(
        (decision as RemoteImage).uri,
        Uri.parse('https://example.com/a.png'),
      );
    });

    test('http is passed through when remote loading is on', () {
      expect(resolve('http://example.com/a.png'), isA<RemoteImage>());
    });

    test('are blocked when remote loading is off', () {
      final decision = resolve('https://example.com/a.png', allowRemote: false);

      expect(
        decision,
        isA<ImageBlocked>().having(
          (d) => d.reason,
          'reason',
          ImageBlockReason.remoteDisabled,
        ),
      );
    });

    test('without a host are blocked', () {
      expect(resolve('https:///a.png'), isA<ImageBlocked>());
    });
  });

  group('relative images', () {
    test('resolve inside the document directory', () {
      final decision = resolve('images/a.png');

      expect(decision, isA<LocalImage>());
      expect((decision as LocalImage).path, '/docs/project/images/a.png');
    });

    test('normalize dot segments that stay inside', () {
      final decision = resolve('./images/../a.png');

      expect((decision as LocalImage).path, '/docs/project/a.png');
    });

    test('decode percent-encoded names', () {
      final decision = resolve('my%20image.png');

      expect((decision as LocalImage).path, '/docs/project/my image.png');
    });

    test('work even when remote loading is off', () {
      expect(resolve('a.png', allowRemote: false), isA<LocalImage>());
    });

    test('are blocked when the document directory is unknown', () {
      expect(resolve('a.png', baseDir: null), isA<ImageBlocked>());
    });
  });

  group('path traversal is blocked for', () {
    for (final src in [
      '../secret.png',
      '../../etc/passwd',
      'images/../../secret.png',
      '%2e%2e/secret.png',
      '..%2Fsecret.png',
      '%2e%2e%2f%2e%2e%2fetc%2fpasswd',
      '/etc/passwd',
      '.',
      '..',
    ]) {
      test(src, () {
        expect(
          resolve(src),
          isA<ImageBlocked>().having(
            (d) => d.reason,
            'reason',
            ImageBlockReason.outsideDocument,
          ),
        );
      });
    }
  });

  group('unsupported sources are blocked:', () {
    for (final src in [
      'file:///etc/passwd',
      'data:image/png;base64,AAAA',
      'content://provider/image',
      'javascript:alert(1)',
      'ftp://example.com/a.png',
      '//example.com/a.png',
      'a%FF.png',
    ]) {
      test(src, () {
        expect(
          resolve(src),
          isA<ImageBlocked>().having(
            (d) => d.reason,
            'reason',
            ImageBlockReason.unsupported,
          ),
        );
      });
    }
  });
}
