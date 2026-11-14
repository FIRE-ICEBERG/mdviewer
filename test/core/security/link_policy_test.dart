import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/core/security/link_policy.dart';

void main() {
  group('safeLinkUri allows', () {
    for (final href in [
      'https://example.com',
      'http://example.com/path?q=1#frag',
      'HTTPS://EXAMPLE.COM',
      '  https://example.com  ',
      'mailto:someone@example.com',
    ]) {
      test(href, () => expect(safeLinkUri(href), isNotNull));
    }

    test('returns the parsed URI', () {
      expect(
        safeLinkUri('https://example.com/a'),
        Uri.parse('https://example.com/a'),
      );
    });
  });

  group('safeLinkUri blocks', () {
    for (final href in [
      'javascript:alert(1)',
      'JavaScript:alert(1)',
      'java\nscript:alert(1)',
      ' javascript:alert(1)',
      'file:///etc/passwd',
      'intent://scan/#Intent;scheme=zxing;end',
      'data:text/html,<script>alert(1)</script>',
      'content://com.example.provider/doc',
      'myapp://open',
      'tel:+123456',
      'sms:+123456',
      'ftp://example.com/file',
      '//example.com/protocol-relative',
      '/absolute/path',
      'relative/path.md',
      '#heading',
      'http:///no-host',
      'https://',
      'mailto:',
      '',
      '   ',
      'ht tp://example.com',
    ]) {
      test('"$href"', () => expect(safeLinkUri(href), isNull));
    }

    test('null', () => expect(safeLinkUri(null), isNull));
  });
}
