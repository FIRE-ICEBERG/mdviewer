import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/theme/app_theme.dart';
import 'package:mdviewer/features/library/presentation/library_screen.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

class MdViewerApp extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // Not AppLocalizations.localizationsDelegates: that list wires the
      // SDK-bundled Material localizations, not the material_ui ones.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const LibraryScreen(),
    );
  }
}
