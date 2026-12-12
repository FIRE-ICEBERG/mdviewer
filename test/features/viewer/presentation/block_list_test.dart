import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/viewer/presentation/block_list.dart';

void main() {
  const itemCount = 2000;

  Future<BlockListController> pumpList(WidgetTester tester) async {
    final controller = BlockListController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlockList(
            controller: controller,
            itemCount: itemCount,
            padding: const EdgeInsets.all(16),
            // Uneven heights: offsets cannot be computed from the index.
            itemBuilder: (context, index) => SizedBox(
              height: 20.0 + (index % 7) * 13,
              child: Text('item $index'),
            ),
          ),
        ),
      ),
    );
    return controller;
  }

  double top(WidgetTester tester, int index) =>
      tester.getTopLeft(find.text('item $index')).dy;

  testWidgets('starts at the first item, below the top padding', (
    tester,
  ) async {
    await pumpList(tester);

    expect(top(tester, 0), 16);
    expect(tester.getTopLeft(find.text('item 0')).dx, 16);
  });

  testWidgets('jumpTo puts a far item at the top of the viewport', (
    tester,
  ) async {
    final controller = await pumpList(tester);

    controller.jumpTo(1500);
    await tester.pump();

    expect(top(tester, 1500), 0);
    expect(find.text('item 0'), findsNothing);
  });

  testWidgets('only items near the viewport are built after a jump', (
    tester,
  ) async {
    final controller = await pumpList(tester);

    controller.jumpTo(1500);
    await tester.pump();

    expect(find.textContaining('item ').evaluate().length, lessThan(80));
  });

  testWidgets('earlier items are reachable by scrolling back from a jump', (
    tester,
  ) async {
    final controller = await pumpList(tester);
    controller.jumpTo(1500);
    await tester.pump();

    await tester.drag(find.byType(BlockList), const Offset(0, 200));
    await tester.pump();

    expect(find.text('item 1499'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('item 1499')).dy,
      lessThanOrEqualTo(top(tester, 1500)),
    );
  });

  testWidgets('items stay in document order around the jump target', (
    tester,
  ) async {
    final controller = await pumpList(tester);
    controller.jumpTo(700);
    await tester.pump();
    await tester.drag(find.byType(BlockList), const Offset(0, 150));
    await tester.pump();

    expect(top(tester, 698), lessThan(top(tester, 699)));
    expect(top(tester, 699), lessThan(top(tester, 700)));
    expect(top(tester, 700), lessThan(top(tester, 701)));
  });

  testWidgets('jumping back to the first item restores the top padding', (
    tester,
  ) async {
    final controller = await pumpList(tester);
    controller.jumpTo(1500);
    await tester.pump();

    controller.jumpTo(0);
    await tester.pump();

    expect(top(tester, 0), 16);
  });

  testWidgets('an out-of-range index is clamped to the last item', (
    tester,
  ) async {
    final controller = await pumpList(tester);

    controller.jumpTo(itemCount + 50);
    await tester.pump();

    expect(top(tester, itemCount - 1), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a detached controller ignores jumps', (tester) async {
    BlockListController().jumpTo(3);

    expect(tester.takeException(), isNull);
  });

  group('after the reader has scrolled', () {
    Future<void> scrollDown(WidgetTester tester, int screens) async {
      for (var i = 0; i < screens; i++) {
        await tester.drag(find.byType(BlockList), const Offset(0, -500));
        await tester.pump();
      }
    }

    testWidgets('a jump backwards lands exactly on the target', (tester) async {
      final controller = await pumpList(tester);
      controller.jumpTo(600);
      await tester.pump();
      await scrollDown(tester, 6);

      controller.jumpTo(300);
      await tester.pump();

      expect(top(tester, 300), 0);
    });

    testWidgets('a jump forwards lands exactly on the target', (tester) async {
      final controller = await pumpList(tester);
      await scrollDown(tester, 6);

      controller.jumpTo(900);
      await tester.pump();

      expect(top(tester, 900), 0);
    });

    testWidgets('a jump builds only the items near the target', (tester) async {
      var builds = 0;
      final controller = BlockListController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlockList(
              controller: controller,
              itemCount: itemCount,
              itemBuilder: (context, index) {
                builds++;
                return SizedBox(
                  height: 20.0 + (index % 7) * 13,
                  child: Text('item $index'),
                );
              },
            ),
          ),
        ),
      );
      controller.jumpTo(1500);
      await tester.pump();
      await scrollDown(tester, 4);

      builds = 0;
      controller.jumpTo(100);
      await tester.pump();

      expect(top(tester, 100), 0);
      expect(builds, lessThan(80));
    });
  });

  testWidgets('a controller moved to a new list stays attached to it', (
    tester,
  ) async {
    final controller = BlockListController();
    Widget list() => BlockList(
      controller: controller,
      itemCount: itemCount,
      itemBuilder: (context, index) =>
          SizedBox(height: 40, child: Text('item $index')),
    );
    await tester.pumpWidget(MaterialApp(home: Center(child: list())));
    // A different parent type: the old list is disposed after the new one
    // has attached.
    await tester.pumpWidget(
      MaterialApp(
        home: Padding(padding: EdgeInsets.zero, child: list()),
      ),
    );

    controller.jumpTo(1500);
    await tester.pump();

    expect(top(tester, 1500), 0);
  });

  testWidgets('scaleOffset keeps the same spot at the top as items scale', (
    tester,
  ) async {
    final controller = BlockListController();
    var scale = 1.0;
    late StateSetter setScale;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            setScale = setState;
            return BlockList(
              controller: controller,
              itemCount: itemCount,
              padding: EdgeInsets.all(10 * scale),
              itemBuilder: (context, index) => SizedBox(
                height: (20.0 + (index % 7) * 13) * scale,
                child: Text('item $index'),
              ),
            );
          },
        ),
      ),
    );
    controller.jumpTo(300);
    await tester.pump();
    await tester.drag(find.byType(BlockList), const Offset(0, -500));
    await tester.pumpAndSettle();
    // The item across the top edge, and how far above the edge it starts.
    final first = [
      for (var i = 300; i < 400; i++)
        if (find.text('item $i').evaluate().isNotEmpty) i,
    ].firstWhere((i) => tester.getBottomLeft(find.text('item $i')).dy > 0);
    final above = top(tester, first);
    expect(above, lessThan(0));

    controller.scaleOffset(2);
    setScale(() => scale = 2);
    await tester.pump();
    expect(top(tester, first), above * 2);

    controller.scaleOffset(0.5);
    setScale(() => scale = 1);
    await tester.pump();
    expect(top(tester, first), above);
  });

  group('onCurrentItemChanged', () {
    /// Fixed 300 px items in a 600 px tall viewport, so the item that takes
    /// up most of it is known from the offset.
    Future<(ScrollController, List<int>)> pumpReporting(
      WidgetTester tester,
    ) async {
      final reported = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: BlockList(
            itemCount: 50,
            onCurrentItemChanged: reported.add,
            itemBuilder: (context, index) =>
                SizedBox(height: 300, child: Text('item $index')),
          ),
        ),
      );
      final scroll = tester
          .widget<Scrollable>(find.byType(Scrollable))
          .controller!;
      return (scroll, reported);
    }

    testWidgets('reports the item that takes up most of the viewport', (
      tester,
    ) async {
      final (scroll, reported) = await pumpReporting(tester);

      // 0-300 is item 0 and 300-600 item 1: a tie goes to the upper one.
      scroll.jumpTo(1000);
      await tester.pump();
      // 1000-1200 of item 3 against 1200-1500 of item 4 and 1500-1600 of 5.
      expect(reported.last, 4);

      scroll.jumpTo(1400);
      await tester.pump();
      // 1400-1500 of 4, 1500-1800 of 5, 1800-2000 of 6.
      expect(reported.last, 5);
    });

    testWidgets('reports a change only once', (tester) async {
      final (scroll, reported) = await pumpReporting(tester);

      scroll.jumpTo(1000);
      await tester.pump();
      scroll.jumpTo(1010);
      await tester.pump();

      expect(reported, [4]);
    });

    testWidgets('reports a new item after scaleOffset', (tester) async {
      final controller = BlockListController();
      final reported = <int>[];
      var height = 300.0;
      late StateSetter setHeight;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              setHeight = setState;
              return BlockList(
                itemCount: 50,
                controller: controller,
                onCurrentItemChanged: reported.add,
                itemBuilder: (context, index) =>
                    SizedBox(height: height, child: Text('item $index')),
              );
            },
          ),
        ),
      );
      tester
          .widget<Scrollable>(find.byType(Scrollable))
          .controller!
          .jumpTo(1000);
      await tester.pump();
      expect(reported.last, 4);

      // 100 px into item 3 becomes 200 px into it, which then fills 400 of
      // the 600 px.
      controller.scaleOffset(2);
      setHeight(() => height = 600);
      await tester.pump();

      expect(reported.last, 3);
    });

    testWidgets('reports the item above the anchor after a jump', (
      tester,
    ) async {
      final controller = BlockListController();
      final reported = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: BlockList(
            itemCount: 50,
            controller: controller,
            onCurrentItemChanged: reported.add,
            itemBuilder: (context, index) =>
                SizedBox(height: 300, child: Text('item $index')),
          ),
        ),
      );
      controller.jumpTo(20);
      await tester.pump();
      expect(reported.last, 20);

      // Up into the items laid out above the anchor: -700 to -100 holds
      // 100 px of item 17, all of 18 and 200 px of 19.
      tester
          .widget<Scrollable>(find.byType(Scrollable))
          .controller!
          .jumpTo(-700);
      await tester.pump();
      expect(reported.last, 18);
    });
  });
}
