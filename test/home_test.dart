import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/features/home/home_screen.dart';

void main() {
  final now = DateTime(2026, 12, 17, 9, 30);

  test('dayLabel names today and yesterday', () {
    expect(dayLabel(DateTime(2026, 12, 17, 0, 5), now: now), 'Today');
    expect(dayLabel(DateTime(2026, 12, 16, 23, 59), now: now), 'Yesterday');
  });

  test('dayLabel uses weekday and date this year, full date otherwise', () {
    expect(dayLabel(DateTime(2026, 12, 10), now: now), 'Thursday, 10 Dec');
    expect(dayLabel(DateTime(2025, 12, 10), now: now), '10 Dec 2025');
  });
}
