import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Home screen: entry point for opening files and browsing recent ones.
class LibraryScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: Center(child: Text(l10n.libraryEmpty)),
    );
  }
}
