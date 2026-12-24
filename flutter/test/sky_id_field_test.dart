import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/widgets/sky_id_field.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The test font is a square per character, wider than the real one.
  Future<EditableTextState> show(
      WidgetTester tester, String id, double width) async {
    final controller = TextEditingController(text: id);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: SkyIdField(controller: controller)),
        ),
      ),
    ));
    return tester.state<EditableTextState>(find.byType(EditableText));
  }

  void expectWhole(WidgetTester tester, EditableTextState s, String id) {
    final r = s.renderEditable;
    expect(r.maxScrollExtent, 0, reason: 'nothing is scrolled out of view');
    final last = r.getLocalRectForCaret(TextPosition(offset: id.length));
    expect(last.right, lessThanOrEqualTo(r.size.width + 0.5));
    expect(last.bottom, lessThanOrEqualTo(r.size.height + 3));
    expect(tester.takeException(), isNull);
  }

  testWidgets('a short ID keeps the large font', (tester) async {
    final s = await show(tester, 'abcdef', 160);
    expect(s.widget.style.fontSize, kSkyIdMaxFontSize);
    expectWhole(tester, s, 'abcdef');
  });

  testWidgets('a longer ID gets a smaller font on the same line',
      (tester) async {
    final s = await show(tester, 'abcdefgh', 160);
    expect(s.widget.style.fontSize, lessThan(kSkyIdMaxFontSize));
    expect(s.widget.style.fontSize, greaterThan(kSkyIdMinFontSize));
    expect(s.renderEditable.size.height, lessThan(2 * kSkyIdMinFontSize));
    expectWhole(tester, s, 'abcdefgh');
  });

  testWidgets('the longest ID is shown whole', (tester) async {
    for (final id in ['W' * kSkyMaxIdLength, 'NUC-i7-11-32-2400-office-room3']) {
      expect(id.length, kSkyMaxIdLength);
      final s = await show(tester, id, 160);
      expect(s.widget.style.fontSize, kSkyIdMinFontSize);
      expectWhole(tester, s, id);
    }
  });

  testWidgets('the size follows a change of ID', (tester) async {
    final s = await show(tester, 'abcdef', 160);
    s.widget.controller.text = 'abcdefghijklmnopqrst';
    await tester.pump();
    final now = tester.state<EditableTextState>(find.byType(EditableText));
    expect(now.widget.style.fontSize, kSkyIdMinFontSize);
    expectWhole(tester, now, 'abcdefghijklmnopqrst');
  });
}
