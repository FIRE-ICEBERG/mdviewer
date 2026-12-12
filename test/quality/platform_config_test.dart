import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';

/// Guards the security and scope decisions that live outside Dart code, so a
/// later change to a manifest or a dependency cannot quietly undo them.
void main() {
  group('Android manifest', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    test('requests the INTERNET permission and nothing else', () {
      final permissions = RegExp('<uses-permission[^>]*android:name="([^"]+)"')
          .allMatches(manifest)
          .map((m) => m.group(1))
          .toList();

      expect(permissions, ['android.permission.INTERNET']);
    });

    test('never asks for broad storage access', () {
      expect(manifest, isNot(contains('EXTERNAL_STORAGE')));
      expect(manifest, isNot(contains('requestLegacyExternalStorage')));
    });

    test('does not allow cleartext traffic', () {
      expect(manifest, isNot(contains('usesCleartextTraffic="true"')));
    });

    test('accepts PDFs for "open with" and the share sheet', () {
      expect(
        RegExp('android:mimeType="application/pdf"').allMatches(manifest),
        hasLength(2),
      );
    });

    test('accepts HTML for "open with" and the share sheet', () {
      expect(
        RegExp('android:mimeType="text/html"').allMatches(manifest),
        hasLength(2),
      );
    });

    test('only accepts content:// URIs for "open with"', () {
      final schemes = RegExp('android:scheme="([^"]+)"')
          .allMatches(manifest)
          .map((m) => m.group(1))
          .toSet();

      expect(schemes, {'content'});
    });

    test('strips the in-app WebView activity that url_launcher ships', () {
      expect(
        manifest,
        matches(
          RegExp(
            r'urllauncher\.WebViewActivity"\s+tools:node="remove"',
            multiLine: true,
          ),
        ),
      );
    });

    test('keeps a single activity instance and no deep-link routing', () {
      expect(manifest, contains('android:launchMode="singleTask"'));
      expect(
        manifest,
        matches(
          RegExp(
            r'flutter_deeplinking_enabled"\s+android:value="false"',
            multiLine: true,
          ),
        ),
      );
    });
  });

  group('iOS Info.plist', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();

    test('registers Markdown, plain text, HTML and PDF documents', () {
      expect(plist, contains('CFBundleDocumentTypes'));
      expect(plist, contains('public.html'));
      expect(plist, contains('net.daringfireball.markdown'));
      expect(plist, contains('public.plain-text'));
      expect(plist, contains('com.adobe.pdf'));
    });

    test('lets iOS copy documents into the Inbox instead of opening them '
        'in place', () {
      expect(
        plist,
        matches(
          RegExp(r'<key>LSSupportsOpeningDocumentsInPlace</key>\s*<false/>'),
        ),
      );
    });

    test('keeps App Transport Security at its secure defaults', () {
      expect(plist, isNot(contains('NSAppTransportSecurity')));
    });

    test('asks for no privacy-sensitive permission', () {
      expect(RegExp('NS[A-Za-z]+UsageDescription').hasMatch(plist), isFalse);
    });

    test('declares exempt encryption so uploads skip export compliance', () {
      expect(
        plist,
        matches(RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>')),
      );
    });

    test('declares English and Korean so system UI follows the app', () {
      final localizations = RegExp(
        r'<key>CFBundleLocalizations</key>\s*<array>(.*?)</array>',
        dotAll: true,
      ).firstMatch(plist);
      expect(localizations, isNotNull);
      final languages = RegExp('<string>([^<]+)</string>')
          .allMatches(localizations!.group(1)!)
          .map((m) => m.group(1))
          .toSet();
      expect(languages, {'en', 'ko'});
    });
  });

  group('iOS localization bundle', () {
    final pbxproj = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();

    test('lists Korean as a known region', () {
      final regions = RegExp(
        r'knownRegions = \((.*?)\);',
        dotAll: true,
      ).firstMatch(pbxproj);
      expect(regions, isNotNull);
      expect(regions!.group(1), contains('ko,'));
    });

    test('bundles a Korean InfoPlist.strings so the binary carries ko', () {
      expect(
        File('ios/Runner/ko.lproj/InfoPlist.strings').existsSync(),
        isTrue,
      );
      expect(pbxproj, contains('InfoPlist.strings in Resources'));
      expect(pbxproj, contains('path = ko.lproj/InfoPlist.strings;'));
    });
  });

  group('iOS privacy manifest', () {
    final manifest = File('ios/Runner/PrivacyInfo.xcprivacy');

    test('exists, declares no tracking, and is bundled with Runner', () {
      final text = manifest.readAsStringSync();
      expect(text, matches(RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>')));
      expect(text, contains('NSPrivacyAccessedAPICategoryUserDefaults'));
      expect(
        File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
        contains('PrivacyInfo.xcprivacy in Resources'),
      );
    });
  });

  group('macOS', () {
    Set<String> keysOf(String path) =>
        RegExp('<key>([^<]+)</key>')
            .allMatches(File(path).readAsStringSync())
            .map((m) => m.group(1)!)
            .toSet();

    const release = {
      'com.apple.security.app-sandbox',
      'com.apple.security.files.user-selected.read-only',
      'com.apple.security.network.client',
    };

    test('Release entitlements grant sandbox, picked-file reading and '
        'outgoing network only', () {
      expect(keysOf('macos/Runner/Release.entitlements'), release);
    });

    test('Debug entitlements add only what hot reload needs', () {
      expect(keysOf('macos/Runner/DebugProfile.entitlements'), {
        ...release,
        'com.apple.security.cs.allow-jit',
        'com.apple.security.network.server',
      });
    });

    group('Info.plist', () {
      final plist = File('macos/Runner/Info.plist').readAsStringSync();

      test('registers Markdown, plain text, HTML and PDF as a viewer', () {
        expect(plist, contains('CFBundleDocumentTypes'));
        expect(plist, contains('net.daringfireball.markdown'));
        expect(plist, contains('public.plain-text'));
        expect(plist, contains('public.html'));
        expect(plist, contains('com.adobe.pdf'));
        expect(plist, contains('<string>Viewer</string>'));
        expect(plist, contains('<string>Alternate</string>'));
        expect(plist, contains('UTImportedTypeDeclarations'));
      });

      test('keeps ATS defaults, asks for no permission and declares exempt '
          'encryption', () {
        expect(plist, isNot(contains('NSAppTransportSecurity')));
        expect(RegExp('NS[A-Za-z]+UsageDescription').hasMatch(plist), isFalse);
        expect(
          plist,
          matches(
            RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>'),
          ),
        );
      });

      test('declares English and Korean so the menu bar can be localized', () {
        final languages = RegExp(
          r'<key>CFBundleLocalizations</key>\s*<array>(.*?)</array>',
          dotAll: true,
        ).firstMatch(plist)?.group(1);
        expect(languages, isNotNull);
        expect(languages, contains('<string>en</string>'));
        expect(languages, contains('<string>ko</string>'));
      });

      test('sets the Mac App Store category', () {
        expect(
          plist,
          matches(
            RegExp(
              r'<key>LSApplicationCategoryType</key>\s*'
              '<string>public.app-category.productivity</string>',
            ),
          ),
        );
      });
    });

    test('bundles a Korean main menu', () {
      expect(
        File('macos/Runner/ko.lproj/MainMenu.strings').existsSync(),
        isTrue,
      );
      final project = File('macos/Runner.xcodeproj/project.pbxproj')
          .readAsStringSync();
      expect(project, contains('ko.lproj/MainMenu.strings'));
      expect(project, matches(RegExp(r'knownRegions = \([^)]*\bko,')));
    });

    test('targets macOS 12 under the shared bundle ID as Folio', () {
      expect(
        File('macos/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
        contains('MACOSX_DEPLOYMENT_TARGET = 12.0;'),
      );
      final xcconfig = File('macos/Runner/Configs/AppInfo.xcconfig')
          .readAsStringSync();
      expect(
        xcconfig,
        contains('PRODUCT_BUNDLE_IDENTIFIER = xyz.agle.mdviewer'),
      );
      expect(xcconfig, contains('PRODUCT_NAME = Folio'));
    });

    test('privacy manifest declares no tracking and is bundled', () {
      final text = File('macos/Runner/PrivacyInfo.xcprivacy')
          .readAsStringSync();
      expect(text, matches(RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>')));
      expect(text, contains('NSPrivacyAccessedAPICategoryUserDefaults'));
      expect(
        File('macos/Runner.xcodeproj/project.pbxproj').readAsStringSync(),
        contains('PrivacyInfo.xcprivacy in Resources'),
      );
    });
  });

  group('native extension lists', () {
    const expected = ['md', 'markdown', 'txt', 'html', 'htm', 'pdf'];

    test('match openableDocumentExtensions on Android', () {
      final kotlin = File(
        'android/app/src/main/kotlin/xyz/agle/mdviewer/MainActivity.kt',
      ).readAsStringSync();

      expect(openableDocumentExtensions, expected);
      expect(
        kotlin,
        contains('SUPPORTED_EXTENSIONS = listOf("${expected.join('", "')}")'),
      );
    });

    test('match openableDocumentExtensions on iOS', () {
      final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();

      expect(swift, contains('["${expected.join('", "')}"]'));
    });

    test('match openableDocumentExtensions on macOS', () {
      final swift = File('macos/Runner/AppDelegate.swift').readAsStringSync();

      expect(swift, contains('["${expected.join('", "')}"]'));
    });
  });

  group('macOS incoming files', () {
    test('macOS size limit matches maxDocumentBytes', () {
      final swift = File('macos/Runner/AppDelegate.swift').readAsStringSync();

      expect(maxDocumentBytes, 10 * 1024 * 1024);
      expect(swift, contains('maxBytes = 10 * 1024 * 1024'));
    });
  });

  group('macOS window channel', () {
    test('MainFlutterWindow closes the window over the channel', () {
      final swift = File('macos/Runner/MainFlutterWindow.swift')
          .readAsStringSync();

      expect(swift, contains('xyz.agle.mdviewer/window'));
      expect(swift, contains('performClose'));
    });
  });

  group('macOS PDF channel', () {
    test('macOS PDF limits match Dart', () {
      final swift = File('macos/Runner/AppDelegate.swift').readAsStringSync();
      final screen = File(
        'lib/features/viewer/presentation/pdf_viewer_screen.dart',
      ).readAsStringSync();
      final detail = File('lib/features/viewer/domain/pdf_detail.dart')
          .readAsStringSync();

      expect(detail, contains('const int pdfMaxRenderWidth = 2048;'));
      expect(
        screen,
        contains('static const int maxRenderWidth = pdfMaxRenderWidth;'),
      );
      expect(swift, contains('maxRenderWidth = 2048'));
      expect(swift, contains('maxRenderHeight: CGFloat = 4096'));
    });
  });

  group('Android release build', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();

    test('signs release with an upload key from key.properties', () {
      expect(gradle, contains('key.properties'));
      expect(gradle, contains('signingConfigs.create("release")'));
    });
  });

  group('dependencies', () {
    final lock = File('pubspec.lock').readAsStringSync();

    test('include no WebView package', () {
      expect(RegExp('^  webview', multiLine: true).hasMatch(lock), isFalse);
    });

    test('include no advertising or analytics SDK', () {
      final banned = RegExp(
        '^  (firebase|google_mobile_ads|sentry|amplitude|mixpanel|appsflyer|'
        'facebook|crashlytics)',
        multiLine: true,
      );

      expect(banned.hasMatch(lock), isFalse);
    });
  });

  group('source', () {
    final sources = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.endsWith('.dart') &&
              !file.path.endsWith('.g.dart') &&
              !file.path.contains('lib/l10n/app_localizations'),
        )
        .toList();

    List<String> filesMatching(RegExp pattern) => [
      for (final file in sources)
        if (pattern.hasMatch(file.readAsStringSync())) file.path,
    ];

    test('never imports the deprecated SDK-bundled Material library', () {
      expect(filesMatching(RegExp('package:flutter/material.dart')), isEmpty);
    });

    test('never uses dynamic', () {
      expect(filesMatching(RegExp(r'\bdynamic\b')), isEmpty);
    });

    test('never references a WebView', () {
      expect(filesMatching(RegExp('WebView', caseSensitive: false)), isEmpty);
    });
  });
}
