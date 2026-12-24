import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/core/push_service.dart';

void main() {
  test('push reports not set up when the build has no Firebase settings', () {
    expect(PushService.instance.isAvailable, isFalse);
    expect(PushService.instance.state, PushState.notConfigured);
  });

  test('only critical incidents pop up while the app is open', () {
    expect(PushService.isForegroundAlert({'severity': 'critical'}), isTrue);
    expect(PushService.isForegroundAlert({'severity': 'high'}), isFalse);
    expect(PushService.isForegroundAlert({'severity': 'medium'}), isFalse);
    expect(PushService.isForegroundAlert({}), isFalse);
  });
}
