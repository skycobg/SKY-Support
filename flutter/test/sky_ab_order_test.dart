import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/sky_ab_order.dart';
import 'package:flutter_hbb/common/widgets/sky_ab_drag.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the order', () {
    test('new computers come last, by ID; removed ones are skipped', () {
      expect(skyOrdered(['a', 'd', 'b', 'c'], ['c', 'gone', 'a']),
          ['c', 'a', 'b', 'd']);
      expect(skyOrdered(['b', 'a'], []), ['a', 'b']);
      expect(skyOrdered(['a', 'b'], ['b', 'b', 'a']), ['b', 'a']);
    });

    test('a computer takes the place of the one it is dropped on', () {
      const ids = ['a', 'b', 'c', 'd'];
      expect(skyMoved(ids, 'a', 'c'), ['b', 'c', 'a', 'd']);
      expect(skyMoved(ids, 'd', 'b'), ['a', 'd', 'b', 'c']);
      expect(skyMoved(ids, 'a', 'd'), ['b', 'c', 'd', 'a']);
      expect(skyMoved(ids, 'b', 'b'), ids);
      expect(skyMoved(ids, 'x', 'b'), ids);
      expect(ids, ['a', 'b', 'c', 'd']);
    });
  });

  group('the mouse', () {
    late List<String> ids;
    late List<String> connected;

    Future<void> show(WidgetTester tester) async {
      ids = [for (var i = 0; i < 20; i++) 'pc$i'];
      connected = [];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ListView(
              children: [
                for (final id in ids)
                  SkyAbDrag(
                    key: ValueKey(id),
                    id: id,
                    label: id,
                    axis: Axis.vertical,
                    isBefore: (d) => ids.indexOf(d) > ids.indexOf(id),
                    onDropped: (d) =>
                        setState(() => ids = skyMoved(ids, d, id)),
                    child: GestureDetector(
                      onTap: () {},
                      onDoubleTap: () => connected.add(id),
                      onLongPress: () {},
                      child: Container(
                          height: 60, color: Colors.grey, child: Text(id)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ));
    }

    Future<void> drag(WidgetTester tester, String from, String to,
        {PointerDeviceKind kind = PointerDeviceKind.mouse,
        int buttons = kPrimaryButton}) async {
      final a = tester.getCenter(find.text(from));
      final b = tester.getCenter(find.text(to));
      final g = await tester.startGesture(a, kind: kind, buttons: buttons);
      for (var i = 1; i <= 10; i++) {
        await g.moveTo(Offset.lerp(a, b, i / 10)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pumpAndSettle();
    }

    testWidgets('drags a computer down and up', (tester) async {
      await show(tester);
      await drag(tester, 'pc0', 'pc2');
      expect(ids.take(4), ['pc1', 'pc2', 'pc0', 'pc3']);
      await drag(tester, 'pc3', 'pc1');
      expect(ids.take(4), ['pc3', 'pc1', 'pc2', 'pc0']);
      expect(connected, isEmpty);
    });

    testWidgets('a shaky double click still connects', (tester) async {
      await show(tester);
      final at = tester.getCenter(find.text('pc1'));
      for (var i = 0; i < 2; i++) {
        final g =
            await tester.startGesture(at, kind: PointerDeviceKind.mouse);
        await g.moveBy(const Offset(3, 3));
        await g.up();
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.pumpAndSettle();
      expect(connected, ['pc1']);
      expect(ids.first, 'pc0');
    });

    testWidgets('the right button and a finger do not move computers',
        (tester) async {
      await show(tester);
      final before = [...ids];
      await drag(tester, 'pc0', 'pc2', buttons: kSecondaryButton);
      expect(ids, before);
      await drag(tester, 'pc4', 'pc1', kind: PointerDeviceKind.touch);
      expect(ids, before);
      // The finger has scrolled the list instead.
      expect(tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
          greaterThan(0));
    });
  });
}
