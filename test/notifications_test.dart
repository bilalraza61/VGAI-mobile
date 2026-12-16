import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/features/notifications/notifications_screen.dart';

void main() {
  test('the bell counts every alert that is not resolved yet', () {
    expect(openAlertCount(active: 5, acknowledged: 2), 7);
  });

  test('acknowledging keeps the alert on the bell until it is resolved', () {
    // One alert moves from active to acknowledged: the number stays the same.
    expect(openAlertCount(active: 4, acknowledged: 3), openAlertCount(active: 5, acknowledged: 2));
  });

  test('no badge when everything is resolved', () {
    expect(openAlertCount(active: 0, acknowledged: 0), 0);
  });
}
