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
}
