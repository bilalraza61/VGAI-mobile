import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/models/models.dart';

void main() {
  group('Incident', () {
    test('parses a backend DBEvent', () {
      final i = Incident.fromJson({
        'id': '550e8400-e29b-41d4-a716-446655440000',
        'camera_id': 'cam_001',
        'event_type': 'weapon',
        'severity': 'CRITICAL',
        'start_ts': 1738400000.0,
        'end_ts': 1738400000.42,
        'confidence': 0.91,
        'model_version': '1.0.0',
        'created_at': 1738400001,
        'snapshot_url': null,
        'status': 'acknowledged',
        'acknowledged_by': 'Ali via Mobile App',
        'acknowledged_at': 1738400100,
      });
      expect(i.severity, 'critical');
      expect(i.status, 'acknowledged');
      expect(i.isActive, isFalse);
      expect(i.isResolved, isFalse);
      expect(i.confidence, closeTo(0.91, 1e-9));
      expect(i.startTime.millisecondsSinceEpoch, 1738400000000);
      expect(i.acknowledgedTime, isNotNull);
      expect(i.snapshotUrl, isNull);
    });

    test('tolerates missing and stringly typed fields', () {
      final i = Incident.fromJson({'id': 7, 'confidence': '0.5', 'start_ts': '10'});
      expect(i.id, '7');
      expect(i.confidence, 0.5);
      expect(i.startTs, 10);
      expect(i.status, 'active');
      expect(i.severity, 'medium');
    });
  });

  test('IncidentNote strips the system prefix', () {
    final n = IncidentNote.fromJson({
      'id': 'n1',
      'content': 'Acknowledged',
      'created_at': 1,
      'user_name': '[System:mobile] Ali',
    });
    expect(n.isSystem, isTrue);
    expect(n.displayName, 'Ali');
  });

  test('LiveSnapshot parses a /stream/global payload', () {
    final s = LiveSnapshot.fromJson({
      'status': {
        'status': 'healthy',
        'uptime_seconds': 3600,
        'cpu_usage': 12.5,
        'memory_used_gb': 4,
        'memory_total_gb': 16,
        'components': {
          'ecs': {'name': 'ecs', 'status': 'running'},
        },
      },
      'cameras': [
        {'id': 'cam_001', 'name': 'Gate', 'source': 'http://192.168.0.5:8080/video', 'status': 'online', 'fps': 5},
        {'id': 'cam_002', 'source': 'rtsp://x', 'status': 'offline'},
      ],
      'stats': {
        'total_events': 42,
        'by_type': {'weapon': 30, 'fire': 12},
        'by_severity': {'CRITICAL': 2, 'high': 3},
        'avg_confidence': 0.8,
      },
      'recentEvents': {'total': 42, 'limit': 5, 'offset': 0, 'events': []},
      'activeEvents': {'total': 5, 'events': []},
      'boxes': {
        'boxes': [
          {'model': 'weapon', 'confidence': 0.9, 'camera_id': 'cam_001', 'bbox': [10, 20, 110, 220], 'age_seconds': 0.4},
        ],
        'count': 1,
      },
    });
    expect(s.status!.components.single.status, 'running');
    expect(s.cameras, hasLength(2));
    expect(s.cameras.first.isOnline, isTrue);
    expect(s.cameras.first.isHttpStream, isTrue);
    expect(s.cameras.last.isHttpStream, isFalse);
    expect(s.cameras.last.name, 'cam_002');
    expect(s.stats.bySeverity['critical'], 2);
    expect(s.stats.openTotal, 5);
    expect(s.activeEvents.total, 5);
    expect(s.boxes.single.bbox, [10, 20, 110, 220]);
  });

  test('LiveSnapshot survives an empty payload', () {
    final s = LiveSnapshot.fromJson({});
    expect(s.status, isNull);
    expect(s.cameras, isEmpty);
    expect(s.boxes, isEmpty);
    expect(s.stats.totalEvents, 0);
  });

  group('UserProfile permissions', () {
    UserProfile p(String role, [String status = 'active']) =>
        UserProfile.fromJson({'id': '1', 'email': 'a@b.c', 'role': role, 'status': status});

    test('viewer is read-only', () {
      expect(p('viewer').canHandleIncidents, isFalse);
    });
    test('officer handles incidents', () {
      expect(p('officer').canHandleIncidents, isTrue);
    });
    test('inactive accounts are not active', () {
      expect(p('admin', 'inactive').isActive, isFalse);
    });
  });

  test('live cameras come first, keeping the server order in each group', () {
    CameraInfo cam(String id, String status) =>
        CameraInfo.fromJson({'id': id, 'name': id, 'status': status, 'source': 'rtsp://x'});
    final sorted = liveFirst([cam('a', 'offline'), cam('b', 'online'), cam('c', 'offline'), cam('d', 'online')]);
    expect(sorted.map((c) => c.id), ['b', 'd', 'a', 'c']);
  });
}
