import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// The macOS menu bar: Open and text-size commands with their shortcuts.
///
/// Other platforms have no menu bar, so [child] is returned as is.
class AppMenuBar extends ConsumerWidget {
  const new({
    required this.onOpen,
    required this.onSettings,
    required this.onSupport,
    required this.onCloseFallback,
    required this.child,
    super.key,
  });

  final VoidCallback onOpen;
  final VoidCallback onSettings;
  final VoidCallback onSupport;

  /// Runs when no focused screen handles Close.
  final VoidCallback onCloseFallback;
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

  /// Standard items as one group, which macOS sets off with separators.
  /// Null when the platform provides none of them.
  static PlatformMenuItemGroup? _group(
    Iterable<PlatformProvidedMenuItemType> types,
  ) {
    final members = _provided(types);
    return members.isEmpty ? null : PlatformMenuItemGroup(members: members);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (defaultTargetPlatform != TargetPlatform.macOS) return child;
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(settingsProvider.notifier);
    // A screen that zooms itself (the PDF viewer) handles the intent; any
    // other screen falls back to the reading text size.
    void resize(SizeStep step) {
      if (sendToFocus(ResizeIntent(step))) return;
      final current = ref.read(settingsProvider).fontScale;
      notifier.setFontScale(switch (step) {
        SizeStep.larger => current + _step,
        SizeStep.smaller => current - _step,
        SizeStep.actual => 1,
      });
    }

    return PlatformMenuBar(
      menus: [
        PlatformMenu(
          label: l10n.appTitle,
          menus: [
            ?_group([PlatformProvidedMenuItemType.about]),
            PlatformMenuItemGroup(
              members: [
                PlatformMenuItem(
                  label: l10n.menuSettings,
                  shortcut: const SingleActivator(
                    LogicalKeyboardKey.comma,
                    meta: true,
                  ),
                  onSelected: onSettings,
                ),
              ],
            ),
            for (final group in const [
              [PlatformProvidedMenuItemType.servicesSubmenu],
              [
                PlatformProvidedMenuItemType.hide,
                PlatformProvidedMenuItemType.hideOtherApplications,
                PlatformProvidedMenuItemType.showAllApplications,
              ],
              [PlatformProvidedMenuItemType.quit],
            ])
              ?_group(group),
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
            PlatformMenuItem(
              label: l10n.menuClose,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyW,
                meta: true,
              ),
              onSelected: () {
                final handled = sendToFocus(const CloseDocumentIntent());
                if (!handled) onCloseFallback();
              },
            ),
          ],
        ),
        PlatformMenu(
          label: l10n.menuEdit,
          menus: [
            PlatformMenuItem(
              label: l10n.menuCopy,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyC,
                meta: true,
              ),
              onSelected: () => sendToFocus(CopySelectionTextIntent.copy),
            ),
            PlatformMenuItem(
              label: l10n.menuSelectAll,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyA,
                meta: true,
              ),
              onSelected: () => sendToFocus(
                const SelectAllTextIntent(SelectionChangedCause.keyboard),
              ),
            ),
            PlatformMenuItem(
              label: l10n.menuFind,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyF,
                meta: true,
              ),
              onSelected: () => sendToFocus(const FindIntent()),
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
              onSelected: () => resize(SizeStep.larger),
            ),
            PlatformMenuItem(
              label: l10n.menuSmallerText,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.minus,
                meta: true,
              ),
              onSelected: () => resize(SizeStep.smaller),
            ),
            PlatformMenuItem(
              label: l10n.menuActualSize,
              shortcut: const SingleActivator(
                LogicalKeyboardKey.digit0,
                meta: true,
              ),
              onSelected: () => resize(SizeStep.actual),
            ),
            ?_group([PlatformProvidedMenuItemType.toggleFullScreen]),
          ],
        ),
        PlatformMenu(
          label: l10n.menuWindow,
          menus: _provided([
            PlatformProvidedMenuItemType.minimizeWindow,
            PlatformProvidedMenuItemType.zoomWindow,
          ]),
        ),
        PlatformMenu(
          label: l10n.menuHelp,
          menus: [
            PlatformMenuItem(label: l10n.menuSupport, onSelected: onSupport),
          ],
        ),
      ],
      child: child,
    );
  }
}
