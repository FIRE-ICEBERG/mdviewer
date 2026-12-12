import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/settings/domain/app_settings.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  // A deliberate exception to "no global singletons": this is route state,
  // not app state, and [isOpen] answers from the live navigator, so a stale
  // route reads as closed. A NavigatorObserver or a provider fed by one is
  // the alternative if more screens need this.
  static Route<void>? _open;

  /// Whether a settings screen is in the navigator stack right now.
  static bool get isOpen {
    final route = _open;
    return route != null && route.navigator != null && route.isActive;
  }

  /// The one way to show the settings; every entry point pushes this.
  static Route<void> route() =>
      _open = MaterialPageRoute<void>(builder: (_) => const SettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final percent = '${(settings.fontScale * 100).round()}%';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              Text(
                l10n.settingsSubtitle,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              _SectionTitle(l10n.settingsTheme),
              // Wrapping avoids squeezed segments at large system text sizes.
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (mode, label, icon) in [
                    (
                      ThemeMode.system,
                      l10n.themeSystem,
                      Icons.brightness_auto_outlined,
                    ),
                    (
                      ThemeMode.light,
                      l10n.themeLight,
                      Icons.light_mode_outlined,
                    ),
                    (ThemeMode.dark, l10n.themeDark, Icons.dark_mode_outlined),
                  ])
                    ChoiceChip(
                      avatar: Icon(icon, size: 18),
                      label: Text(label),
                      selected: settings.themeMode == mode,
                      showCheckmark: false,
                      onSelected: (_) => notifier.setThemeMode(mode),
                    ),
                ],
              ),
              _SectionTitle(l10n.settingsReading),
              _SettingsPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.settingsTextSize,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          percent,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: settings.fontScale,
                      min: AppSettings.minFontScale,
                      max: AppSettings.maxFontScale,
                      divisions: 12,
                      label: percent,
                      semanticFormatterCallback: (value) =>
                          '${(value * 100).round()}%',
                      onChanged: notifier.setFontScale,
                    ),
                    const Divider(),
                    const SizedBox(height: 16),
                    Text(
                      l10n.readingPreviewLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.6,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.readingPreviewTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 22 * settings.fontScale,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.readingPreviewBody,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontSize: 16 * settings.fontScale,
                        height: 1.7,
                      ),
                    ),
                  ],
                ),
              ),
              _SectionTitle(l10n.settingsPrivacy),
              _SettingsPanel(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.settingsRemoteImages),
                  subtitle: Text(l10n.settingsRemoteImagesHint),
                  value: settings.allowRemoteImages,
                  onChanged: (allow) =>
                      notifier.setAllowRemoteImages(allow: allow),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  const new({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    shape: RoundedRectangleBorder(
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(20),
    ),
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
}

class _SectionTitle extends StatelessWidget {
  const new(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    ),
  );
}
