import 'package:flutter/gestures.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/security/image_policy.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/domain/search.dart';
import 'package:mdviewer/features/viewer/presentation/code_block_view.dart';
import 'package:mdviewer/features/viewer/presentation/code_highlighter.dart';
import 'package:mdviewer/features/viewer/presentation/md_image.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

/// Renders one [DocBlock] from its already parsed syntax tree.
///
/// The widgets are built once and reused until an input changes, so scrolling
/// a block back into view or rebuilding an ancestor does not redo the work.
class BlockView extends StatefulWidget {
  const new({
    required this.block,
    required this.styleSheet,
    required this.baseDir,
    required this.allowRemoteImages,
    required this.onTapLink,
    this.highlights,
    super.key,
  });

  final DocBlock block;

  /// Search matches to mark in this block, if any.
  final BlockHighlights? highlights;
  final MarkdownStyleSheet styleSheet;

  /// Directory that relative image paths resolve against.
  final String? baseDir;
  final bool allowRemoteImages;

  /// Called with the raw, unvalidated link target.
  final ValueChanged<String?> onTapLink;

  @override
  State<BlockView> createState() => _BlockViewState();
}

class _BlockViewState extends State<BlockView>
    implements MarkdownBuilderDelegate {
  final List<GestureRecognizer> _recognizers = [];
  List<Widget>? _children;

  @override
  void didUpdateWidget(BlockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.block != widget.block ||
        oldWidget.highlights != widget.highlights ||
        oldWidget.styleSheet != widget.styleSheet ||
        oldWidget.baseDir != widget.baseDir ||
        oldWidget.allowRemoteImages != widget.allowRemoteImages) {
      _children = null;
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  GestureRecognizer createLink(String text, String? href, String title) {
    final recognizer = TapGestureRecognizer()
      ..onTap = () => widget.onTapLink(href);
    _recognizers.add(recognizer);
    return recognizer;
  }

  // Only reached for `pre` blocks without a custom builder; ours has one.
  @override
  TextSpan formatText(MarkdownStyleSheet styleSheet, String code) =>
      TextSpan(style: styleSheet.code, text: code);

  List<Widget> _buildChildren() {
    _disposeRecognizers();
    final styleSheet = widget.styleSheet;
    final highlights = widget.highlights;
    final node = highlights == null
        ? widget.block.node
        : highlightNode(
            widget.block.node,
            highlights.matches,
            current: highlights.current,
          );
    return MarkdownBuilder(
      delegate: this,
      selectable: false,
      styleSheet: styleSheet,
      imageDirectory: null,
      imageBuilder: (uri, title, alt) => MdImage(
        decision: resolveImage(
          uri,
          baseDir: widget.baseDir,
          allowRemote: widget.allowRemoteImages,
        ),
        alt: alt,
      ),
      checkboxBuilder: (checked) => _TaskCheckbox(
        checked: checked,
        style: styleSheet.checkbox,
        padding: styleSheet.listBulletPadding,
      ),
      bulletBuilder: null,
      // Builders must keep isBlockElement() false: the package appends every
      // block-level builder tag to a global list on each build.
      builders: {'pre': _CodeBlockBuilder(styleSheet.code)},
      paddingBuilders: const {},
      listItemCrossAxisAlignment: MarkdownListItemCrossAxisAlignment.baseline,
    ).build([node]);
  }

  @override
  Widget build(BuildContext context) {
    final children = _children ??= _buildChildren();
    final content = children.length == 1
        ? children.single
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          );
    return widget.block.headingLevel == null
        ? content
        : Semantics(header: true, child: content);
  }
}

class _CodeBlockBuilder extends MarkdownElementBuilder {
  new(this._textStyle);

  final TextStyle? _textStyle;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final code = element.children?.firstOrNull;
    final languageClass = code is md.Element ? code.attributes['class'] : null;
    // Search marks arrive as `mark` children of the code element.
    final highlights = <CodeHighlight>[];
    var offset = 0;
    final codeChildren =
        (code is md.Element ? code : element).children ?? const <md.Node>[];
    for (final child in codeChildren) {
      final end = offset + child.textContent.length;
      if (child is md.Element && child.tag.startsWith('mark')) {
        highlights.add((
          start: offset,
          end: end,
          current: child.tag == 'mark-current',
        ));
      }
      offset = end;
    }
    final text = element.textContent;
    return CodeBlockView(
      code: text.endsWith('\n') ? text.substring(0, text.length - 1) : text,
      language: languageClass?.replaceFirst('language-', ''),
      textStyle: _textStyle,
      highlights: highlights,
    );
  }
}

/// Read-only task list marker.
class _TaskCheckbox extends StatelessWidget {
  const new({required this.checked, required this.style, this.padding});

  final bool checked;
  final TextStyle? style;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Icon(
        checked ? Icons.check_box : Icons.check_box_outline_blank,
        size: style?.fontSize,
        color: style?.color,
        semanticLabel: checked ? l10n.taskDone : l10n.taskOpen,
      ),
    );
  }
}
