import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('options that are on by default are stored as N when turned off', () {
    for (final o in kOptionsOnByDefault) {
      expect(bool2option(o, false), 'N', reason: o);
      expect(bool2option(o, true), 'Y', reason: o);
      expect(option2bool(o, bool2option(o, false)), false, reason: o);
    }
  });
}
