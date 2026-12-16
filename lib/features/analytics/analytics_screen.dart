import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/connection_banner.dart';

/// Detection statistics and pipeline performance, mirroring the dashboard's
/// Analytics page. Data comes from the live feed, so it updates by itself.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final snap = live.value?.snapshot;
    final targets = ref.watch(performanceTargetsProvider).value ?? const PerformanceTargets();

    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(liveProvider);
          ref.invalidate(performanceTargetsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (snap != null) const ConnectionBanner(),
            if (snap == null && live.value?.error == null)
              const Padding(
                padding: EdgeInsets.only(top: 120),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (snap == null)
              const OfflineView(compact: true)
            else ...[
              _SummaryGrid(stats: snap.stats),
              const SizedBox(height: 16),
              _Section(
                title: 'Open incidents by severity',
                child: _SeverityBreakdown(bySeverity: snap.stats.bySeverity),
              ),
              _Section(
                title: 'Detections by type',
                child: _TypeBars(byType: snap.stats.byType),
              ),
              _Section(
                title: 'Detection confidence',
                subtitle: 'Last ${snap.stats.confidenceHistory.length} detections',
                child: _ConfidenceChart(points: snap.stats.confidenceHistory),
              ),
              _Section(
                title: 'Performance',
                child: _PerformanceTable(stats: snap.stats, status: snap.status, targets: targets),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Center(
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.stats});
  final EventStats stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tiles = [
      _Tile('Total detections', '${stats.totalEvents}', Icons.insights, scheme.primary),
      _Tile(
        'Avg confidence',
        stats.totalEvents == 0 ? '–' : percent(stats.avgConfidence),
        Icons.verified_outlined,
        VG.green,
      ),
      _Tile('Open incidents', '${stats.openTotal}', Icons.pending_actions, VG.amber),
      _Tile(
        'Open critical',
        '${stats.bySeverity['critical'] ?? 0}',
        Icons.error_outline,
        severityColor('critical'),
      ),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.9,
      children: tiles,
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, this.icon, this.color);
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

const _severityOrder = ['critical', 'high', 'medium', 'low'];

class _SeverityBreakdown extends StatelessWidget {
  const _SeverityBreakdown({required this.bySeverity});
  final Map<String, int> bySeverity;

  @override
  Widget build(BuildContext context) {
    final keys = [
      ..._severityOrder.where(bySeverity.containsKey),
      ...bySeverity.keys.where((k) => !_severityOrder.contains(k)),
    ].where((k) => (bySeverity[k] ?? 0) > 0).toList();
    final total = keys.fold<int>(0, (a, k) => a + bySeverity[k]!);
    if (total == 0) return const _Empty('No open incidents');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 14,
            child: Row(
              children: [
                for (final k in keys)
                  Expanded(
                    flex: bySeverity[k]!,
                    child: Container(color: severityColor(k)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final k in keys)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: severityColor(k), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text('${titleCase(k)}  ${bySeverity[k]}', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _TypeBars extends StatelessWidget {
  const _TypeBars({required this.byType});
  final Map<String, int> byType;

  @override
  Widget build(BuildContext context) {
    final entries = byType.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) return const _Empty('No detections yet');
    final max = entries.first.value;
    final theme = Theme.of(context);

    return Column(
      children: [
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Icon(eventIcon(e.key), size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                SizedBox(
                  width: 72,
                  child: Text(
                    eventLabel(e.key),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 14,
                        width: math.max(4, c.maxWidth * e.value / max),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 40,
                  child: Text(
                    '${e.value}',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ConfidenceChart extends StatelessWidget {
  const _ConfidenceChart({required this.points});
  final List<ConfidencePoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const _Empty('No detections yet');
    final theme = Theme.of(context);
    final fmt = DateFormat('HH:mm');
    final small = theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final avg = points.fold<double>(0, (a, p) => a + p.confidence) / points.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 160,
          child: CustomPaint(
            size: Size.infinite,
            painter: _LinePainter(
              values: points.map((p) => p.confidence).toList(),
              line: theme.colorScheme.primary,
              grid: theme.colorScheme.outlineVariant,
              threshold: VG.amber,
              label: small ?? const TextStyle(fontSize: 10),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: 32),
          child: Row(
            children: [
              Text(fmt.format(points.first.time), style: small),
              const Spacer(),
              Text(fmt.format(points.last.time), style: small),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Average ${percent(avg)}. Dashed line: 50%; detections below it count toward '
          'the false-positive rate.',
          style: small,
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.values,
    required this.line,
    required this.grid,
    required this.threshold,
    required this.label,
  });
  final List<double> values;
  final Color line;
  final Color grid;
  final Color threshold;
  final TextStyle label;

  static const _left = 32.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - _left;
    final h = size.height - 8;
    double y(double v) => 4 + h * (1 - v);

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final v in [0.0, 0.25, 0.5, 0.75, 1.0]) {
      if (v != 0.5) canvas.drawLine(Offset(_left, y(v)), Offset(size.width, y(v)), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: '${(v * 100).round()}%', style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y(v) - tp.height / 2));
    }

    // Dashed 50% threshold.
    final dash = Paint()
      ..color = threshold
      ..strokeWidth = 1.5;
    for (var x = _left; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, y(0.5)), Offset(math.min(x + 4, size.width), y(0.5)), dash);
    }

    final n = values.length;
    double x(int i) => n == 1 ? _left + w / 2 : _left + w * i / (n - 1);
    final path = Path()..moveTo(x(0), y(values[0]));
    for (var i = 1; i < n; i++) {
      path.lineTo(x(i), y(values[i]));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(Offset(x(i), y(values[i])), 3.5, Paint()..color = values[i] < 0.5 ? threshold : line);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.values.length != values.length ||
      !List.generate(values.length, (i) => old.values[i] == values[i]).every((e) => e) ||
      old.line != line;
}

enum MetricHealth { good, warning, critical, idle }

class PerformanceMetric {
  const PerformanceMetric(this.name, this.target, this.current, this.health, [this.note]);
  final String name;
  final String target;
  final String current;
  final MetricHealth health;
  final String? note;
}

/// Same targets and thresholds as the dashboard's Performance Metrics table.
List<PerformanceMetric> buildPerformanceMetrics(
  EventStats stats,
  SystemStatus? status,
  PerformanceTargets t,
) {
  final idle = (status?.runningCameras ?? 0) == 0;
  MetricHealth within(double v, double target, double warnFactor) => v <= target
      ? MetricHealth.good
      : v <= target * warnFactor
      ? MetricHealth.warning
      : MetricHealth.critical;

  final latencyMs = stats.avgProcessingDelay * 1000;
  final fps = status?.processingFps ?? 0;
  final mem = status?.memoryUsedGb ?? 0;
  final fpr = stats.falsePositiveRate;

  return [
    PerformanceMetric(
      'Latency',
      '< ${t.latencyMs.toStringAsFixed(0)} ms',
      idle
          ? '–'
          : latencyMs > 0
          ? '${latencyMs.toStringAsFixed(0)} ms'
          : 'No events yet',
      idle || latencyMs == 0 ? MetricHealth.idle : within(latencyMs, t.latencyMs, 4),
      'Camera to database, last 50 events',
    ),
    PerformanceMetric(
      'Processing FPS',
      '≤ ${t.fpsCap.toStringAsFixed(0)} cap',
      idle
          ? '–'
          : fps == 0
          ? 'No frames'
          : fps.toStringAsFixed(1),
      idle ? MetricHealth.idle : within(fps, t.fpsCap, 1.2),
      'Frames per second across all cameras',
    ),
    PerformanceMetric(
      'Memory',
      '< ${t.memoryGb.toStringAsFixed(1)} GB',
      status == null ? '–' : '${mem.toStringAsFixed(1)} GB',
      status == null
          ? MetricHealth.idle
          : mem > t.memoryGb
          ? MetricHealth.critical
          : mem > t.memoryGb * 0.8
          ? MetricHealth.warning
          : MetricHealth.good,
    ),
    PerformanceMetric(
      'False positives',
      '< ${t.falsePositiveRate.toStringAsFixed(1)}%',
      idle ? '–' : '${fpr.toStringAsFixed(1)}%',
      idle ? MetricHealth.idle : within(fpr, t.falsePositiveRate, 3),
      'Detections under 50% confidence',
    ),
  ];
}

class _PerformanceTable extends StatelessWidget {
  const _PerformanceTable({required this.stats, required this.status, required this.targets});
  final EventStats stats;
  final SystemStatus? status;
  final PerformanceTargets targets;

  Color _color(MetricHealth h) => switch (h) {
    MetricHealth.good => VG.green,
    MetricHealth.warning => VG.amber,
    MetricHealth.critical => VG.red,
    MetricHealth.idle => VG.mutedForeground,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metrics = buildPerformanceMetrics(stats, status, targets);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Column(
      children: [
        for (final (i, m) in metrics.indexed) ...[
          if (i > 0) const Divider(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.name, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                    Text('Target ${m.target}', style: muted),
                    if (m.note != null) Text(m.note!, style: muted),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(m.current, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Pill(titleCase(m.health.name), color: _color(m.health)),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }
}
