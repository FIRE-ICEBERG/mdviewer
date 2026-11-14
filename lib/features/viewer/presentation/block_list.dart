import 'package:material_ui/material_ui.dart';

/// Jumps a [BlockList] to an item by index.
class BlockListController {
  _BlockListState? _state;

  /// Shows item [index] at the top of the viewport. Out-of-range indexes are
  /// clamped; does nothing while no list is attached.
  void jumpTo(int index) => _state?._jumpTo(index);
}

/// A lazy vertical list of unevenly sized items that can jump straight to any
/// index.
///
/// A plain `ListView` cannot do that: it only knows the offset of items it
/// has already laid out. This list is anchored instead. The viewport's
/// `center` is the target item, items after it grow downwards and items
/// before it grow upwards, both lazily. Jumping moves the anchor and resets
/// the scroll offset, which is exact and costs the same for any distance,
/// whether or not the reader has scrolled.
class BlockList extends StatefulWidget {
  const new({
    required this.itemCount,
    required this.itemBuilder,
    this.controller,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final BlockListController? controller;
  final EdgeInsets padding;

  @override
  State<BlockList> createState() => _BlockListState();
}

class _BlockListState extends State<BlockList> {
  static const _centerKey = ValueKey<String>('block-list-center');

  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: -widget.padding.top,
  );
  int _anchor = 0;

  /// Bumped on every jump. Keying the slivers by it discards their children,
  /// whose cached offsets belong to the old anchor; reused, they make layout
  /// walk back through every item in between and land on the wrong one.
  int _jumps = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
  }

  @override
  void didUpdateWidget(BlockList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._state = null;
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    widget.controller?._state = null;
    _scroll.dispose();
    super.dispose();
  }

  void _jumpTo(int index) {
    if (widget.itemCount == 0) return;
    setState(() {
      _anchor = index.clamp(0, widget.itemCount - 1);
      _jumps++;
    });
    // The top padding sits above the first item, in negative scroll space.
    // ponytail: no animation, and a target near the end leaves blank space
    // below it. Animate or clamp to the real end if that bothers readers.
    if (_scroll.hasClients) {
      _scroll.jumpTo(_anchor == 0 ? -widget.padding.top : 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = widget.padding;
    final anchor = _anchor.clamp(0, widget.itemCount);
    return Scrollbar(
      controller: _scroll,
      child: CustomScrollView(
        controller: _scroll,
        center: _centerKey,
        slivers: [
          // Laid out upwards from the anchor: child 0 is the item just
          // before it.
          SliverPadding(
            padding: padding.copyWith(bottom: 0),
            sliver: SliverList.builder(
              key: ValueKey(('before', _jumps)),
              itemCount: anchor,
              itemBuilder: (context, index) =>
                  widget.itemBuilder(context, anchor - 1 - index),
            ),
          ),
          SliverPadding(
            key: _centerKey,
            padding: padding.copyWith(top: 0),
            sliver: SliverList.builder(
              key: ValueKey(('after', _jumps)),
              itemCount: widget.itemCount - anchor,
              itemBuilder: (context, index) =>
                  widget.itemBuilder(context, anchor + index),
            ),
          ),
        ],
      ),
    );
  }
}
