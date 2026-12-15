import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vgai_mobile/core/providers.dart';
import 'package:vgai_mobile/core/ui.dart';
import 'package:vgai_mobile/features/analytics/analytics_screen.dart';
import 'package:vgai_mobile/models/models.dart';

void main() {
  test('EventStats parses analytics fields from the stats payload', () {
    final s = EventStats.fromJson({
      'total_events': 12,
      'by_type': {'fire': 7, 'weapon': 5},
      'by_severity': {'CRITICAL': 2},
      'avg_confidence': 0.81,
      'confidence_history': [
        {'id': 'a', 'event_type': 'fire', 'confidence': 0.9, 'created_at': 1700000000.5},
        {'id': 'b', 'event_type': 'weapon', 'confidence': '0.4', 'created_at': 1700000060},
        'junk',
      ],
      'avg_processing_delay': 0.32,
      'false_positive_rate': 8.3,
    });
    expect(s.confidenceHistory, hasLength(2));
    expect(s.confidenceHistory[1].confidence, 0.4);
    expect(s.confidenceHistory[0].time.isBefore(s.confidenceHistory[1].time), isTrue);
    expect(s.avgProcessingDelay, 0.32);
    expect(s.falsePositiveRate, 8.3);
    expect(s.bySeverity['critical'], 2);
  });

  test('EventStats tolerates missing analytics fields', () {
    final s = EventStats.fromJson({'total_events': 0});
    expect(s.confidenceHistory, isEmpty);
    expect(s.avgProcessingDelay, 0);
  });

  test('SystemStatus sums FPS of running, enabled cameras only', () {
    final st = SystemStatus.fromJson({
      'status': 'healthy',
      'memory_used_gb': 3.2,
      'components': {
        'cameras': {
          'name': 'Cameras',
          'status': '2/3 running',
          'details': {
            'cameras': {
              'c1': {'is_running': true, 'enabled': true, 'fps_actual': 4.5},
              'c2': {'is_running': true, 'enabled': true, 'fps_actual': 5},
              'c3': {'is_running': false, 'enabled': true, 'fps_actual': 9},
            },
          },
        },
      },
    });
    expect(st.runningCameras, 2);
    expect(st.processingFps, 9.5);
  });

  test('PerformanceTargets reads settings and falls back to defaults', () {
    final t = PerformanceTargets.fromSettings({
      'cameras': {'targetLatencyMs': 800, 'globalFpsTarget': 0, 'targetMemoryGb': '6'},
    });
    expect(t.latencyMs, 800);
    expect(t.fpsCap, 15); // 0 is not a usable target
    expect(t.memoryGb, 6);
    expect(t.falsePositiveRate, 5);
  });

  group('performance metrics', () {
    const targets = PerformanceTargets();
    SystemStatus status({double fps = 10, double mem = 2, int running = 1}) => SystemStatus(
          status: 'healthy',
          uptimeSeconds: 0,
          cpuUsage: 0,
          memoryUsedGb: mem,
          memoryTotalGb: 16,
          components: const [],
          runningCameras: running,
          processingFps: fps,
        );
    EventStats stats({double delay = 0.2, double fpr = 1}) => EventStats(
        totalEvents: 10,
        byType: const {},
        bySeverity: const {},
        avgConfidence: 0.8,
        avgProcessingDelay: delay,
        falsePositiveRate: fpr);

    test('all good within targets', () {
      final m = buildPerformanceMetrics(stats(), status(), targets);
      expect(m.map((e) => e.health), everyElement(MetricHealth.good));
    });

    test('uses the dashboard thresholds', () {
      final m = buildPerformanceMetrics(
          stats(delay: 1.5, fpr: 20), status(fps: 17, mem: 7), targets);
      expect(m[0].health, MetricHealth.warning); // 1500ms <= 4x500
      expect(m[1].health, MetricHealth.warning); // 17 <= 1.2x15
      expect(m[2].health, MetricHealth.warning); // 7GB > 80% of 8
      expect(m[3].health, MetricHealth.critical); // 20% > 3x5
    });

    test('idle when no camera is running', () {
      final m = buildPerformanceMetrics(stats(), status(running: 0), targets);
      expect(m[0].current, 'Idle');
      expect(m[1].health, MetricHealth.idle);
    });
  });

  testWidgets('Analytics screen renders live data without layout errors', (tester) async {
    final snap = LiveSnapshot.fromJson({
      'status': {
        'status': 'healthy',
        'memory_used_gb': 3,
        'memory_total_gb': 16,
        'components': {
          'cameras': {
            'name': 'Cameras',
            'status': '1/1 running',
            'details': {
              'cameras': {
                'cam1': {'is_running': true, 'enabled': true, 'fps_actual': 8},
              },
            },
          },
        },
      },
      'stats': {
        'total_events': 40,
        'by_type': {'fire': 25, 'weapon': 10, 'fall': 5},
        'by_severity': {'critical': 3, 'high': 2, 'low': 1},
        'avg_confidence': 0.77,
        'confidence_history': [
          for (var i = 0; i < 15; i++)
            {'event_type': 'fire', 'confidence': 0.3 + i * 0.04, 'created_at': 1700000000 + i * 60},
        ],
        'avg_processing_delay': 0.3,
        'false_positive_rate': 4.2,
      },
    });
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        liveProvider.overrideWith((ref) => Stream.value(LiveState(snapshot: snap))),
        performanceTargetsProvider.overrideWith((ref) async => const PerformanceTargets()),
      ],
      child: MaterialApp(theme: buildTheme(Brightness.dark), home: const AnalyticsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Total detections'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);
    expect(find.text('Detections by type'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('False positives'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('8.0'), findsOneWidget); // processing FPS
    expect(tester.takeException(), isNull);
  });
}
