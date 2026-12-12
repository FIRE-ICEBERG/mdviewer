import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// The macOS menu bar: Open and text-size commands with their shortcuts.
///
/// Other platforms have no menu bar, so [child] is returned as is.
class AppMenuBar extends ConsumerWidget {
  const new({required this.onOpen, required this.child, super.key});

  final VoidCallback onOpen;
  final Widget child;

  static const double _step = 0.1;

  /// A standard item, only where the platform provides it.
  static List<PlatformMenuItem> _provided(
    Iterable<PlatformProvidedMenuItemType> types,
  ) => [
    for (final type in types)
      if (PlatformProvidedMenuItem.hasMenu(type))
        PlatformProvidedMenuItem(type: type),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (defaultTargetPlatform != TargetPlatform.macOS) return child;
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(settingsProvider.notifier);
    void resize(double Function(double current) next) =>
        notifier.setFontScale(next(ref.read(settingsProvider).fontScale));

    return PlatformMenuBar(
      menus: [
        PlatformMenu(
          label: l10n.appTitle,
          menus: [
            ..._provided([PlatformProvidedMenuItemType.about]),
            ..._provided([PlatformProvidedMenuItemType.servicesSubmenu]),
            ..._provided([
              PlatformProvidedMenuItemType.hide,
              PlatformProvidedMenuItemType.hideOtherApplications,
              PlatformProvidedMenuItemType.showAllApplications,
            ]),
            ..._provided([PlatformProvidedMenuItemType.quit]),
          ],
        ),
        PlatformMenu(
          label: l10n.menuFile,
          menus: [
            PlatformMenuItem(
              label: l10n.menuOpen,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyO,
                meta: true,
              ),
              onSelected: onOpen,
            ),
          ],
        ),
        PlatformMenu(
          label: l10n.menuView,
          menus: [
            PlatformMenuItem(
              label: l10n.menuLargerText,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.equal,
                meta: true,
              ),
              onSelected: () => resize((current) => current + _step),
            ),
            PlatformMenuItem(
              label: l10n.menuSmallerText,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.minus,
                meta: true,
              ),
              onSelected: () => resize((current) => current - _step),
            ),
            PlatformMenuItem(
              label: l10n.menuActualSize,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.digit0,
                meta: true,
              ),
              onSelected: () => resize((_) => 1),
            ),
            ..._provided([PlatformProvidedMenuItemType.toggleFullScreen]),
          ],
        ),
        PlatformMenu(
          label: l10n.menuWindow,
          menus: _provided([
            PlatformProvidedMenuItemType.minimizeWindow,
            PlatformProvidedMenuItemType.zoomWindow,
          ]),
        ),
      ],
      child: child,
    );
  }
}
