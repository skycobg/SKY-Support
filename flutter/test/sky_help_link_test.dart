import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/common/sky_help.dart';

String _d(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');

void main() {
  test('takes the request from a link, and nothing else', () {
    final req = {
      'product': 'zapper',
      'title': 'Иван Петров',
      'rows': [
        {'k': 'Акаунт', 'v': 'ivan@abv.bg'}
      ],
    };
    expect(skyHelpLinkData(_d(req)), req);
    expect(skyHelpLinkData(base64Url.encode(utf8.encode(jsonEncode(req)))), req);
    expect(skyHelpLinkData(_d({'title': 'no product'})), isEmpty);
    expect(skyHelpLinkData(_d(['product'])), isEmpty);
    expect(skyHelpLinkData('not base64 !'), isEmpty);
    expect(skyHelpLinkData(_d({'product': 'zapper', 'x': 'a' * 70000})), isEmpty);
  });
}
