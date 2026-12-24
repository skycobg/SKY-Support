import 'package:flutter_hbb/common/sky_update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const newer = {
    'latest': '1.5.1-8',
    'current': '1.5.1-7',
    'newer': true,
    'url': 'https://zapper.sky.bg/support/x.apk'
  };

  setUp(() => SkyUpdate.apply({'latest': '1.5.1-7', 'newer': false, 'url': ''}));

  test('a newer version shows the notice', () {
    SkyUpdate.apply(newer);
    expect(SkyUpdate.latest.value, '1.5.1-8');
    expect(SkyUpdate.url, newer['url']);
  });

  test('no notice when there is nothing newer', () {
    SkyUpdate.apply({...newer, 'newer': false});
    expect(SkyUpdate.latest.value, '');
  });

  test('an unreachable server keeps what is known', () {
    SkyUpdate.apply(newer);
    SkyUpdate.apply({'error': 'timeout'});
    expect(SkyUpdate.latest.value, '1.5.1-8');
  });
}
