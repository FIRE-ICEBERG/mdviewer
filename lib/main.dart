import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/app.dart';
import 'package:mdviewer/core/preferences.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Loaded before the first frame so the stored theme applies immediately.
  final (preferences, supportDirectory) = await (
    loadPreferences(),
    getApplicationSupportDirectory(),
  ).wait;
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        recentsDirectoryProvider.overrideWithValue(
          Directory(p.join(supportDirectory.path, 'recents')),
        ),
      ],
      child: const MdViewerApp(),
    ),
  );
}
