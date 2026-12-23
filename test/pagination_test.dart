import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/features/incidents/incidents_screen.dart';

void main() {
  test('page count rounds up and is at least 1', () {
    expect(pageCount(81, 20), 5);
    expect(pageCount(80, 20), 4);
    expect(pageCount(1, 20), 1);
    expect(pageCount(0, 20), 1);
  });

  test('range label for first, middle and last page', () {
    expect(pageRangeLabel(0, 20, 81), '1–20 of 81');
    expect(pageRangeLabel(1, 20, 81), '21–40 of 81');
    expect(pageRangeLabel(4, 20, 81), '81–81 of 81');
    expect(pageRangeLabel(0, 20, 7), '1–7 of 7');
    expect(pageRangeLabel(0, 20, 0), '0 of 0');
  });

  test('Incidents opens on active alerts unless the link asks otherwise', () {
    expect(statusFromLink(null), 'active');
    expect(statusFromLink(''), 'active');
    expect(statusFromLink('all'), isNull);
    expect(statusFromLink('resolved'), 'resolved');
  });
}
