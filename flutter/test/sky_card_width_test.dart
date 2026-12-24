import 'package:dynamic_layouts/dynamic_layouts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/widgets/sky_card_width.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const space = 12.0;

  test('one column takes the whole width', () {
    expect(skyCardWidth(345, space), 345 - space);
  });

  test('the columns share the whole width and never go past it', () {
    for (var w = 232.0; w < 3000; w += 7.3) {
      final card = skyCardWidth(w, space);
      final columns = (w / (card + space)).floor();
      final used = columns * (card + space);
      expect(card, greaterThanOrEqualTo(kSkyMinCardWidth));
      expect(used, lessThanOrEqualTo(w));
      expect(w - used, lessThan(columns + 1), reason: 'width $w');
    }
  });

  test('a list narrower than a card keeps the smallest card', () {
    expect(skyCardWidth(100, space), kSkyMinCardWidth);
  });

  // The list as in peers_view.dart, with plain boxes.
  Future<List<Rect>> cards(WidgetTester tester, double available) async {
    await tester.binding.setSurfaceSize(const Size(1600, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: available,
          child: LayoutBuilder(builder: (context, constraints) {
            final width = skyCardWidth(constraints.maxWidth, space);
            return DynamicGridView.builder(
                gridDelegate: const SliverGridDelegateWithWrapping(
                    mainAxisSpacing: space / 2, crossAxisSpacing: space),
                itemCount: 4,
                itemBuilder: (context, i) =>
                    SizedBox(key: ValueKey(i), width: width, height: 42));
          }),
        ),
      ),
    ));
    return [for (var i = 0; i < 4; i++) tester.getRect(find.byKey(ValueKey(i)))];
  }

  testWidgets('a narrow window: one card on a row, to the edge',
      (tester) async {
    final r = await cards(tester, 345);
    expect(r[0].right, 345 - space);
    expect(r[1].left, 0);
    expect(r[1].top, greaterThan(r[0].top));
  });

  testWidgets('a wide window, then narrower: the rows are full', (tester) async {
    var r = await cards(tester, 1000);
    expect(r[3].top, r[0].top);
    expect(r[3].right, closeTo(1000 - space, 4));
    r = await cards(tester, 500);
    expect(r[1].top, r[0].top);
    expect(r[1].right, closeTo(500 - space, 2));
    expect(r[2].left, 0);
  });
}
