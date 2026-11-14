import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/settings/domain/app_settings.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final percent = '${(settings.fontScale * 100).round()}%';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        children: [
          _SectionTitle(l10n.settingsTheme),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text(l10n.themeSystem),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text(l10n.themeLight),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text(l10n.themeDark),
                ),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (selection) =>
                  notifier.setThemeMode(selection.first),
            ),
          ),
          _SectionTitle(l10n.settingsTextSize),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                Expanded(
                  child: Slider(
                    value: settings.fontScale,
                    min: AppSettings.minFontScale,
                    max: AppSettings.maxFontScale,
                    divisions: 12,
                    label: percent,
                    semanticFormatterCallback: (value) =>
                        '${(value * 100).round()}%',
                    onChanged: notifier.setFontScale,
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: Text(percent, textAlign: TextAlign.end),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: Text(l10n.settingsRemoteImages),
            subtitle: Text(l10n.settingsRemoteImagesHint),
            value: settings.allowRemoteImages,
            onChanged: (allow) => notifier.setAllowRemoteImages(allow: allow),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
