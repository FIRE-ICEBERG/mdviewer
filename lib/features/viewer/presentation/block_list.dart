import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderSliverList;
import 'package:material_ui/material_ui.dart';

/// Jumps a [BlockList] to an item by index.
class BlockListController {
  _BlockListState? _state;

  /// Shows item [index] at the top of the viewport. Out-of-range indexes are
  /// clamped; does nothing while no list is attached.
  void jumpTo(int index) => _state?._jumpTo(index);

  void _detach(_BlockListState state) {
    if (_state == state) _state = null;
  }

  /// Keeps the same spot of the same item at the top of the viewport while
  /// every item and the padding scale by [factor] along the scroll axis.
  ///
  /// The item at the top becomes the anchor and the offset into it is
  /// scaled, so items above it are not re-measured. Call it in the same
  /// frame as the change that rescales the items: the offset is corrected
  /// without a scroll, for the next layout, with the new sizes, to use. A
  /// jump would be checked against the old sizes first.
  void scaleOffset(double factor) => _state?._scaleOffset(factor);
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
    this.onCurrentItemChanged,
    super.key,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final BlockListController? controller;
  final EdgeInsets padding;

  /// Called with the index of the item that takes up most of the viewport
  /// whenever that changes, after the frame that changed it. Ties go to
  /// the upper item.
  final ValueChanged<int>? onCurrentItemChanged;

  @override
  State<BlockList> createState() => _BlockListState();
}

class _BlockListState extends State<BlockList> {
  static const _centerKey = ValueKey<String>('block-list-center');

  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: -widget.padding.top,
  );
  int _anchor = 0;

  /// Replaced on every jump. New keys discard the slivers' children, whose
  /// cached offsets belong to the old anchor or the old sizes; reused, they
  /// make layout walk back through every item in between and land on the
  /// wrong one. Global, so that [_scaleOffset] can read the laid-out items.
  GlobalKey _beforeKey = GlobalKey();
  GlobalKey _afterKey = GlobalKey();

  void _newSlivers() {
    _beforeKey = GlobalKey();
    _afterKey = GlobalKey();
  }

  /// The item last reported to [BlockList.onCurrentItemChanged].
  int _current = 0;
  bool _currentCheckScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _scroll.addListener(_scheduleCurrentCheck);
  }

  /// Checks the current item once the frame has laid out the new offset;
  /// at most once a frame however often the offset moves.
  void _scheduleCurrentCheck() {
    if (widget.onCurrentItemChanged == null || _currentCheckScheduled) return;
    _currentCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _currentCheckScheduled = false;
      if (!mounted || !_scroll.hasClients) return;
      final current = _mostVisible();
      if (current == null || current == _current) return;
      _current = current;
      widget.onCurrentItemChanged?.call(current);
    });
  }

  @override
  void didUpdateWidget(BlockList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    // A list that replaced this one may already hold the controller.
    widget.controller?._detach(this);
    _scroll
      ..removeListener(_scheduleCurrentCheck)
      ..dispose();
    super.dispose();
  }

  void _jumpTo(int index) {
    if (widget.itemCount == 0) return;
    setState(() {
      _anchor = index.clamp(0, widget.itemCount - 1);
      _newSlivers();
    });
    // The top padding sits above the first item, in negative scroll space.
    // ponytail: no animation, and a target near the end leaves blank space
    // below it. Animate or clamp to the real end if that bothers readers.
    if (_scroll.hasClients) {
      _scroll.jumpTo(_anchor == 0 ? -widget.padding.top : 0);
    }
    // The jump may leave the offset where it was, which notifies nobody.
    _scheduleCurrentCheck();
  }

  void _scaleOffset(double factor) {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    stopScrolling(position);
    final top = _itemAt(position.pixels);
    if (top == null) {
      // Above the first item, in the top padding, which scales too.
      position.correctPixels(position.pixels * factor);
      _scheduleCurrentCheck();
      return;
    }
    final (index, offset) = top;
    setState(() {
      _anchor = index;
      _newSlivers();
    });
    position.correctPixels(offset * factor);
    // A correction notifies nobody, and other items may now fill the most.
    _scheduleCurrentCheck();
  }

  /// The laid-out item that covers most of the viewport, the upper one on
  /// a tie. Null when no item is laid out there.
  int? _mostVisible() {
    final position = _scroll.position;
    final top = position.pixels;
    final bottom = top + position.viewportDimension;
    int? best;
    var bestExtent = 0.0;
    // Items before the anchor grow upwards from 0, the others downwards.
    for (final (key, after) in [(_beforeKey, false), (_afterKey, true)]) {
      final list = key.currentContext?.findRenderObject();
      if (list is! RenderSliverList) continue;
      for (var child = list.firstChild; child != null;) {
        final offset = list.childScrollOffset(child) ?? 0;
        final height = child.size.height;
        final start = after ? offset : -offset - height;
        final extent = math.min(bottom, start + height) - math.max(top, start);
        final index = after
            ? _anchor + list.indexOf(child)
            : _anchor - 1 - list.indexOf(child);
        if (extent > bestExtent ||
            (extent == bestExtent && extent > 0 && index < best!)) {
          best = index;
          bestExtent = extent;
        }
        child = list.childAfter(child);
      }
    }
    return best;
  }

  /// The laid-out item at scroll offset [pixels], and how far into it that
  /// offset is. Null when no item is there.
  (int, double)? _itemAt(double pixels) {
    // The anchor's top is at 0. Items before it grow upwards, so their
    // offsets count up from the anchor too.
    final after = pixels >= 0;
    final depth = after ? pixels : -pixels;
    final list = (after ? _afterKey : _beforeKey).currentContext
        ?.findRenderObject();
    if (list is! RenderSliverList) return null;
    for (var child = list.firstChild; child != null;) {
      final start = list.childScrollOffset(child) ?? 0;
      final end = start + child.size.height;
      if (depth >= start && depth < end) {
        final index = list.indexOf(child);
        return after
            ? (_anchor + index, depth - start)
            : (_anchor - 1 - index, end - depth);
      }
      child = list.childAfter(child);
    }
    return null;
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
              key: _beforeKey,
              itemCount: anchor,
              itemBuilder: (context, index) =>
                  widget.itemBuilder(context, anchor - 1 - index),
            ),
          ),
          SliverPadding(
            key: _centerKey,
            padding: padding.copyWith(top: 0),
            sliver: SliverList.builder(
              key: _afterKey,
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

/// Ends whatever moves [position], leaving it where it is, before its
/// offset is corrected.
///
/// A fling runs a simulation in absolute offsets, so after a correction it
/// would carry on from the old ones and snap the list back. A drag in
/// progress ends too; the reader drags again.
void stopScrolling(ScrollPosition position) {
  // Jumping to where it already is only ends the running activity.
  position.jumpTo(position.pixels);
}
