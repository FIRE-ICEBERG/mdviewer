import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/viewer/presentation/code_highlighter.dart';
import 'package:mdviewer/features/viewer/presentation/markdown_style.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// A fenced code block: language label, copy button and horizontally
/// scrollable, syntax-highlighted code.
class CodeBlockView extends StatefulWidget {
  const new({
    required this.code,
    required this.textStyle,
    this.language,
    this.highlights = const [],
    super.key,
  });

  final String code;
  final String? language;
  final TextStyle? textStyle;

  /// Search matches to mark on top of the syntax colors.
  final List<CodeHighlight> highlights;

  @override
  State<CodeBlockView> createState() => _CodeBlockViewState();
}

class _CodeBlockViewState extends State<CodeBlockView> {
  // Highlighting is the expensive part, so it runs once per code, language
  // and brightness rather than on every rebuild.
  late TextSpan _span;
  Brightness? _spanBrightness;

  @override
  void didUpdateWidget(CodeBlockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code ||
        oldWidget.language != widget.language) {
      _spanBrightness = null;
    }
  }

  TextSpan _spanFor(Brightness brightness) {
    if (_spanBrightness != brightness) {
      _span =
          highlightCode(widget.code, widget.language, brightness: brightness) ??
          TextSpan(text: widget.code);
      _spanBrightness = brightness;
    }
    return _span;
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).codeCopied;
    await Clipboard.setData(ClipboardData(text: widget.code));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.language ?? '',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_outlined, size: 18),
                tooltip: AppLocalizations.of(context).copyCode,
                onPressed: _copy,
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Text.rich(
              markRanges(
                _spanFor(theme.brightness),
                widget.highlights,
                style: matchStyle(colors),
                currentStyle: currentMatchStyle(colors),
              ),
              style: widget.textStyle?.copyWith(
                backgroundColor: Colors.transparent,
              ),
              softWrap: false,
            ),
          ),
        ],
      ),
    );
  }
}
