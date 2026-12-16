import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/features/notifications/notifications_screen.dart';

void main() {
  test('nothing is unread before the first total is recorded', () {
    expect(unreadCount(total: 81, seen: null), 0);
  });

  test('counts alerts that arrived since the last visit', () {
    expect(unreadCount(total: 84, seen: 81), 3);
    expect(unreadCount(total: 81, seen: 81), 0);
  });

  test('deleted incidents never make the count negative', () {
    expect(unreadCount(total: 70, seen: 81), 0);
  });
}
