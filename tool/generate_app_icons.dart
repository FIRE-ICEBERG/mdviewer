import 'dart:convert';
import 'dart:io';

/// Generates launcher resources while preserving unrelated Xcode settings.
Future<void> main() async {
  final project = File('ios/Runner.xcodeproj/project.pbxproj');
  if (!File('flutter_launcher_icons.yaml').existsSync() ||
      !project.existsSync()) {
    stderr.writeln('Run this script from the MD Viewer repository root.');
    exitCode = 1;
    return;
  }

  final originalProject = project.readAsBytesSync();
  try {
    // flutter_launcher_icons 0.14.4 rewrites every ASSETCATALOG build setting.
    // Runner already uses AppIcon, so no project-setting changes are needed.
    final generator = await Process.start(Platform.resolvedExecutable, [
      'run',
      'flutter_launcher_icons',
    ], mode: ProcessStartMode.inheritStdio);
    exitCode = await generator.exitCode;
  } finally {
    project.writeAsBytesSync(originalProject);
  }

  if (exitCode != 0) return;
  final catalog = File(
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json',
  );
  final Object? contents = jsonDecode(catalog.readAsStringSync());
  catalog.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(contents)}\n',
  );
}
