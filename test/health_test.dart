import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/models/models.dart';

SystemStatus _status(String overall, List<ComponentState> comps) =>
    SystemStatus(status: overall, uptimeSeconds: 0, cpuUsage: 0, memoryUsedGb: 0, memoryTotalGb: 0, components: comps);

void main() {
  test('overall status maps to plain levels', () {
    expect(healthLevel('healthy'), HealthLevel.ok);
    expect(healthLevel('degraded'), HealthLevel.issues);
    expect(healthLevel('unhealthy'), HealthLevel.down);
    expect(healthLevel(''), HealthLevel.unknown);
  });

  test('services are named for people, not machines', () {
    final lines = serviceLines(
      _status('degraded', [
        ComponentState('Event Classification Service', 'stopped'),
        ComponentState('Redis', 'connected'),
        ComponentState('Cameras', '2/3 running'),
      ]),
    );
    expect(lines.map((l) => l.label), ['Detection', 'Alert delivery', 'Cameras']);
    expect(lines[0].level, HealthLevel.issues);
    expect(lines[1].state, 'Working');
    expect(lines[2].state, '2 of 3 running');
    expect(lines[2].level, HealthLevel.issues);
  });

  test('all cameras running reads as ok', () {
    final line = serviceLines(_status('healthy', [ComponentState('Cameras', '3/3 running')])).single;
    expect(line.state, 'All 3 running');
    expect(line.level, HealthLevel.ok);
  });

  test('stopped cameras pull a healthy server down to issues', () {
    final s = _status('healthy', [ComponentState('Redis', 'connected'), ComponentState('Cameras', '0/3 running')]);
    expect(overallHealth(s), HealthLevel.issues);
    expect(overallHealth(_status('healthy', [ComponentState('Cameras', '3/3 running')])), HealthLevel.ok);
  });
}
