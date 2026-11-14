import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';

/// How a search match is painted.
TextStyle matchStyle(ColorScheme colors) => TextStyle(
  backgroundColor: colors.tertiaryContainer,
  color: colors.onTertiaryContainer,
);

/// How the match the reader is currently on is painted.
TextStyle currentMatchStyle(ColorScheme colors) =>
    TextStyle(backgroundColor: colors.tertiary, color: colors.onTertiary);

/// Builds the Markdown style sheet from the app theme.
///
/// Built from plain painting types only, so it does not depend on the
/// SDK-bundled Material library that flutter_markdown_plus still imports.
///
/// [fontScale] is the reader's text size setting. It only changes styles, so
/// applying it never needs the document to be parsed again.
MarkdownStyleSheet buildMarkdownStyleSheet(
  ThemeData theme, {
  double fontScale = 1,
}) {
  final colors = theme.colorScheme;
  final size = theme.textTheme.bodyLarge!.fontSize! * fontScale;
  final body = theme.textTheme.bodyLarge!.copyWith(
    color: colors.onSurface,
    fontSize: size,
    height: 1.5,
  );
  TextStyle heading(double factor) => body.copyWith(
    fontSize: size * factor,
    fontWeight: FontWeight.w700,
    height: 1.25,
  );

  final sheet = MarkdownStyleSheet(
    a: TextStyle(
      color: colors.primary,
      decoration: TextDecoration.underline,
      decorationColor: colors.primary,
    ),
    p: body,
    pPadding: EdgeInsets.zero,
    code: body.copyWith(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Menlo', 'Courier'],
      fontSize: size * 0.9,
      backgroundColor: colors.surfaceContainerHighest,
    ),
    h1: heading(2),
    h1Padding: EdgeInsets.zero,
    h2: heading(1.5),
    h2Padding: EdgeInsets.zero,
    h3: heading(1.25),
    h3Padding: EdgeInsets.zero,
    h4: heading(1.1),
    h4Padding: EdgeInsets.zero,
    h5: heading(1),
    h5Padding: EdgeInsets.zero,
    h6: heading(0.9),
    h6Padding: EdgeInsets.zero,
    em: const TextStyle(fontStyle: FontStyle.italic),
    strong: const TextStyle(fontWeight: FontWeight.w700),
    del: const TextStyle(decoration: TextDecoration.lineThrough),
    blockquote: body.copyWith(color: colors.onSurfaceVariant),
    img: body,
    checkbox: body.copyWith(color: colors.primary),
    blockSpacing: 12,
    listIndent: 24,
    listBullet: body,
    listBulletPadding: const EdgeInsets.only(right: 4),
    tableHead: body.copyWith(fontWeight: FontWeight.w600),
    tableBody: body,
    tableHeadAlign: TextAlign.start,
    tablePadding: EdgeInsets.zero,
    tableBorder: TableBorder.all(color: colors.outlineVariant),
    // Intrinsic widths make the package wrap wide tables in a horizontal
    // scroll view instead of squeezing every column onto the screen.
    tableColumnWidth: const IntrinsicColumnWidth(),
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    tableCellsDecoration: const BoxDecoration(),
    blockquotePadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
    blockquoteDecoration: BoxDecoration(
      border: Border(left: BorderSide(color: colors.outline, width: 4)),
    ),
    codeblockPadding: const EdgeInsets.all(12),
    codeblockDecoration: BoxDecoration(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: colors.outlineVariant)),
    ),
  );
  // Search wraps matches in `mark` elements. Registering a style for the tag
  // lets the package render them as ordinary inline text, so trimming and
  // link taps keep working, which a custom element builder would lose.
  sheet.styles['mark'] = matchStyle(colors);
  sheet.styles['mark-current'] = currentMatchStyle(colors);
  return sheet;
}
