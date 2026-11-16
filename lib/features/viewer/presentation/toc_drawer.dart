import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Drawer listing the document's headings, indented by level.
class TocDrawer extends StatelessWidget {
  const new({required this.headings, required this.onSelected, super.key});

  final List<DocHeading> headings;
  final ValueChanged<DocHeading> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Indent relative to the shallowest heading, so a document that starts
    // at "##" is not pushed to the right for nothing.
    final topLevel = headings.fold(6, (level, h) => math.min(level, h.level));
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 8, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.tableOfContents,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .closeButtonTooltip,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: headings.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(l10n.tocEmpty, textAlign: TextAlign.center),
                      ),
                    )
                  : ListView.builder(
                      itemCount: headings.length,
                      itemBuilder: (context, index) {
                        final heading = headings[index];
                        final depth = heading.level - topLevel;
                        return InkWell(
                          onTap: () => onSelected(heading),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                16.0 + depth * 16,
                                8,
                                16,
                                8,
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  heading.text,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: depth == 0
                                      ? theme.textTheme.titleSmall
                                      : theme.textTheme.bodyMedium,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
