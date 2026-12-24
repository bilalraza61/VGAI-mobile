import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/core/push_service.dart';

void main() {
  test('push reports not set up when the build has no Firebase settings', () {
    expect(PushService.instance.isAvailable, isFalse);
    expect(PushService.instance.state, PushState.notConfigured);
  });
}
