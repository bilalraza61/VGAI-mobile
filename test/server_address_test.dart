import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/core/server_address.dart';

// Tests run as debug builds, where plain http:// is allowed for Wi-Fi testing.
// Release builds reject it (allowPlainHttp is false there).
void main() {
  test('tests run with plain HTTP allowed, like other debug builds', () {
    expect(allowPlainHttp, isTrue);
  });

  test('server address is tidied up', () {
    expect(normalizeServerUrl('  192.168.1.10:8000/  '), 'http://192.168.1.10:8000');
    expect(normalizeServerUrl('https://vision.example.com///'), 'https://vision.example.com');
    expect(normalizeServerUrl('https://vision.example.com/api'), 'https://vision.example.com/api');
  });

  test('unusable addresses are refused with a message', () {
    for (final bad in ['', '   ', 'ftp://vision.example.com', 'https://', 'http://:8000']) {
      expect(() => normalizeServerUrl(bad), throwsA(isA<FormatException>()), reason: bad);
    }
  });

  test('only http(s) addresses with a host may carry the sign-in token', () {
    expect(isAllowedServerUrl('https://vision.example.com/events'), isTrue);
    expect(isAllowedServerUrl('http://192.168.1.10:8000/events'), isTrue);
    expect(isAllowedServerUrl('ws://vision.example.com'), isFalse);
    expect(isAllowedServerUrl('not a url'), isFalse);
  });
}
