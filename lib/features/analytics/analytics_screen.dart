import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/connection_banner.dart';

/// Detection statistics and pipeline performance, mirroring the dashboard's
/// Analytics page, drawn as charts. Data comes from the live feed, so it
/// updates by itself.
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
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
              const SizedBox(height: 12),
              _Section(
                title: 'Open incidents by severity',
                child: _SeverityDonut(bySeverity: snap.stats.bySeverity),
              ),
              _Section(
                title: 'Detections by type',
                child: _TypeColumns(byType: snap.stats.byType),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        decoration: BoxDecoration(color: VG.card, borderRadius: BorderRadius.circular(VG.radius + 4)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: Text(title, style: VGText.section.copyWith(fontSize: 17.5))),
                if (subtitle != null) Text(subtitle!, style: VGText.small),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 120,
    child: Center(child: Text(text, style: VGText.meta)),
  );
}

// --------------------------------------------------------------- summary --

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.stats});
  final EventStats stats;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _Tile('Total detections', '${stats.totalEvents}', Icons.radar_rounded, VG.primary),
      _Tile(
        'Avg confidence',
        stats.totalEvents == 0 ? '–' : percent(stats.avgConfidence),
        Icons.verified_outlined,
        VG.green,
      ),
      _Tile('Open incidents', '${stats.openTotal}', Icons.pending_actions_rounded, VG.amber),
      _Tile('Open critical', '${stats.bySeverity['critical'] ?? 0}', Icons.gpp_maybe_rounded, VG.red),
    ];
    // Two equal columns, two equal rows.
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: 12),
            Expanded(child: tiles[1]),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: tiles[2]),
            const SizedBox(width: 12),
            Expanded(child: tiles[3]),
          ],
        ),
      ],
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
    return Container(
      // Grows with the text (large system font sizes) instead of clipping it.
      constraints: const BoxConstraints(minHeight: 108),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VG.card,
        borderRadius: BorderRadius.circular(VG.radius + 4),
        gradient: RadialGradient(
          center: const Alignment(1.1, -1.2),
          radius: 1.4,
          colors: [color.withValues(alpha: 0.18), VG.card],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
                child: Icon(icon, size: 17, color: color),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: VGText.figure),
              const SizedBox(height: 4),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: VGText.small),
            ],
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- severity --

const _severityOrder = ['critical', 'high', 'medium', 'low'];

class _SeverityDonut extends StatelessWidget {
  const _SeverityDonut({required this.bySeverity});
  final Map<String, int> bySeverity;

  @override
  Widget build(BuildContext context) {
    final keys = [
      ..._severityOrder.where(bySeverity.containsKey),
      ...bySeverity.keys.where((k) => !_severityOrder.contains(k)),
    ].where((k) => (bySeverity[k] ?? 0) > 0).toList();
    final total = keys.fold<int>(0, (a, k) => a + bySeverity[k]!);
    if (total == 0) return const _Empty('No open incidents');

    return Row(
      children: [
        SizedBox(
          width: 132,
          height: 132,
          child: CustomPaint(
            painter: _DonutPainter([for (final k in keys) (bySeverity[k]!.toDouble(), severityColor(k))]),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$total', style: VGText.figure),
                  const SizedBox(height: 2),
                  const Text('open', style: VGText.small),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 22),
        Expanded(
          child: Column(
            children: [
              for (final k in keys)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: severityColor(k), borderRadius: BorderRadius.circular(3)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(titleCase(k), style: const TextStyle(fontSize: 14.5))),
                      Text(
                        '${bySeverity[k]}',
                        style: VGText.meta.copyWith(color: VG.foreground, fontWeight: FontWeight.w600, fontSize: 14.5),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(percent(bySeverity[k]! / total), textAlign: TextAlign.right, style: VGText.small),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices);
  final List<(double, Color)> slices;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = VG.muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    final total = slices.fold<double>(0, (a, s) => a + s.$1);
    const gap = 0.05; // radians between slices
    var start = -math.pi / 2;
    for (final (v, c) in slices) {
      final sweep = math.pi * 2 * v / total;
      canvas.drawArc(
        rect,
        start + (slices.length > 1 ? gap / 2 : 0),
        math.max(0.01, sweep - (slices.length > 1 ? gap : 0)),
        false,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.slices.toString() != slices.toString();
}

// ------------------------------------------------------------------ type --

Color _typeColor(String type) {
  final t = type.toLowerCase();
  if (t.contains('fire') || t.contains('smoke')) return VG.amber;
  if (t.contains('fall')) return VG.purple;
  if (t.contains('weapon') || t.contains('gun') || t.contains('knife')) return VG.red;
  return VG.primary;
}

/// The three alert types the system detects, always in the same order.
const _alertTypes = ['weapon', 'fire', 'fall'];

/// Counts per alert type, folding the backend's labels (e.g. "fall_detected")
/// into the three types. Anything else is kept under its own name.
Map<String, int> groupByAlertType(Map<String, int> byType) {
  final out = {for (final t in _alertTypes) t: 0};
  for (final e in byType.entries) {
    final t = _alertTypes.where((t) => e.key.toLowerCase().contains(t)).firstOrNull;
    out.update(t ?? e.key, (v) => v + e.value, ifAbsent: () => e.value);
  }
  return out;
}

/// One column per alert type, always all three, so the chart keeps its shape
/// and an empty type reads as zero rather than missing.
class _TypeColumns extends StatelessWidget {
  const _TypeColumns({required this.byType});
  final Map<String, int> byType;

  @override
  Widget build(BuildContext context) {
    final counts = groupByAlertType(byType);
    final max = counts.values.fold<int>(0, math.max);
    if (max == 0) return const _Empty('No detections yet');
    const chartHeight = 130.0;

    return SizedBox(
      height: chartHeight + 84,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final e in counts.entries)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${e.value}',
                    style: VGText.meta.copyWith(
                      color: e.value == 0 ? VG.mutedForeground : VG.foreground,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: e.value / max),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (_, f, _) => Container(
                      width: 44,
                      height: math.max(4, chartHeight * f),
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(4)),
                        gradient: e.value == 0
                            ? null
                            : LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [_typeColor(e.key), _typeColor(e.key).withValues(alpha: 0.35)],
                              ),
                        color: e.value == 0 ? VG.secondary : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  EventIcon(e.key, size: 17, color: e.value == 0 ? VG.mutedForeground : _typeColor(e.key)),
                  const SizedBox(height: 4),
                  Text(eventLabel(e.key), maxLines: 1, overflow: TextOverflow.ellipsis, style: VGText.small),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ confidence --

/// Confidence of the latest detections, oldest to newest, as a line on a
/// 0–100% scale with the 50% false-positive line. The line turns amber where
/// it dips under that line. The headline is the average; tap or drag along
/// the chart to see any detection and when it happened.
class _ConfidenceChart extends StatefulWidget {
  const _ConfidenceChart({required this.points});
  final List<ConfidencePoint> points;

  @override
  State<_ConfidenceChart> createState() => _ConfidenceChartState();
}

class _ConfidenceChartState extends State<_ConfidenceChart> {
  int? _picked; // null = the latest detection

  static const _plotHeight = 156.0;

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) return const _Empty('No detections yet');
    final picked = (_picked ?? points.length - 1).clamp(0, points.length - 1);
    final avg = points.fold<double>(0, (a, p) => a + p.confidence) / points.length;
    final low = points.where((p) => p.confidence < 0.5).length;
    final p = points[picked];
    final time = DateFormat('HH:mm');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Headline: the average, and how many fell under the line.
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(percent(avg), style: VGText.figure.copyWith(fontFeatures: const [])),
            const SizedBox(width: 8),
            const Padding(
              padding: EdgeInsets.only(bottom: 3),
              child: Text('average', style: VGText.meta),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(
                    low == 0 ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                    size: 16,
                    color: low == 0 ? VG.green : VG.amber,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      low == 0 ? 'None below 50%' : '$low below 50%',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VGText.meta.copyWith(color: VG.foreground),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // The picked detection; tap or drag across the chart to change it.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: VG.muted, borderRadius: BorderRadius.circular(VG.radiusFrame)),
          child: Row(
            children: [
              EventIcon(p.eventType, size: 17, color: VG.foreground),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  eventLabel(p.eventType),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Text(time.format(p.time), style: VGText.meta),
              const Spacer(),
              if (p.confidence < 0.5) ...[
                const Icon(Icons.warning_amber_rounded, size: 15, color: VG.amber),
                const SizedBox(width: 4),
              ],
              Text(
                percent(p.confidence),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) {
            void pick(Offset o) =>
                setState(() => _picked = _ConfidencePainter.indexAt(o.dx, points.length, c.maxWidth));
            // Painted text does not inherit the page's font, so hand it over.
            final label = DefaultTextStyle.of(context).style.merge(VGText.small.copyWith(fontSize: 11));
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => pick(d.localPosition),
              onHorizontalDragUpdate: (d) => pick(d.localPosition),
              // The line draws itself in once, left to right, when the chart
              // first appears; live updates after that just repaint.
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, reveal, _) => CustomPaint(
                  size: Size(c.maxWidth, _plotHeight),
                  painter: _ConfidencePainter(
                    values: [for (final p in points) p.confidence],
                    picked: picked,
                    label: label,
                    reveal: reveal,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: _ConfidencePainter.left),
          child: Row(
            children: [
              Text(time.format(points.first.time), style: VGText.small),
              const Spacer(),
              Text(time.format(points.last.time), style: VGText.small),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 18,
          runSpacing: 6,
          children: [
            _Key(ring: false, text: 'Confidence'),
            _Key(ring: true, text: 'Below 50%, likely a false positive'),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.ring, required this.text});

  /// An amber ring (a detection under the line), else a short stretch of the line.
  final bool ring;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ring
          ? Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: VG.amber, width: 2),
              ),
            )
          : Container(
              width: 14,
              height: 2.5,
              decoration: BoxDecoration(color: VG.primary, borderRadius: BorderRadius.circular(2)),
            ),
      const SizedBox(width: 6),
      Flexible(child: Text(text, style: VGText.small)),
    ],
  );
}

class _ConfidencePainter extends CustomPainter {
  _ConfidencePainter({required this.values, required this.picked, required this.label, this.reveal = 1});
  final List<double> values;
  final int picked;
  final TextStyle label;

  /// How much of the line is drawn, 0 to 1, for the draw-in.
  final double reveal;

  /// Room for the scale on the left, and for the picked dot at the edges.
  static const left = 34.0;
  static const _inset = 6.0;
  static const _right = 10.0;
  static const _top = 10.0;
  static const _bottom = 8.0;

  /// Where detection [i] of [n] sits across a chart [width] wide: the oldest
  /// at the left edge, the newest at the right.
  static double xAt(int i, int n, double width) {
    final from = left + _inset, to = width - _right;
    return n == 1 ? (from + to) / 2 : from + (to - from) * i / (n - 1);
  }

  /// The detection nearest to [dx], so a tap anywhere picks one.
  static int indexAt(double dx, int n, double width) {
    if (n <= 1) return 0;
    final from = left + _inset, to = width - _right;
    return ((dx - from) / (to - from) * (n - 1)).round().clamp(0, n - 1);
  }

  /// A smooth curve through [p] that never overshoots the points (monotone
  /// cubic), so it cannot suggest a value above 100% or one nobody measured.
  static Path _curve(List<Offset> p) {
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    final n = p.length;
    final d = [for (var i = 0; i < n - 1; i++) (p[i + 1].dy - p[i].dy) / (p[i + 1].dx - p[i].dx)];
    final m = List<double>.filled(n, 0);
    m[0] = d[0];
    m[n - 1] = d[n - 2];
    for (var i = 1; i < n - 1; i++) {
      m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2;
    }
    for (var i = 0; i < n - 1; i++) {
      if (d[i] == 0) {
        m[i] = 0;
        m[i + 1] = 0;
        continue;
      }
      final a = m[i] / d[i], b = m[i + 1] / d[i], s = a * a + b * b;
      if (s > 9) {
        final t = 3 / math.sqrt(s);
        m[i] = t * a * d[i];
        m[i + 1] = t * b * d[i];
      }
    }
    for (var i = 0; i < n - 1; i++) {
      final h = (p[i + 1].dx - p[i].dx) / 3;
      path.cubicTo(
        p[i].dx + h,
        p[i].dy + m[i] * h,
        p[i + 1].dx - h,
        p[i + 1].dy - m[i + 1] * h,
        p[i + 1].dx,
        p[i + 1].dy,
      );
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - _top - _bottom;
    double y(double v) => _top + h * (1 - v.clamp(0.0, 1.0));
    final n = values.length;
    final plot = Rect.fromLTRB(0, y(1), size.width, y(0));

    // Hairlines at 0 and 100%, with the scale on the left.
    final grid = Paint()
      ..color = VG.secondary
      ..strokeWidth = 1;
    for (final v in const [0.0, 0.5, 1.0]) {
      if (v != 0.5) canvas.drawLine(Offset(left, y(v)), Offset(size.width, y(v)), grid);
      final tp = TextPainter(
        text: TextSpan(text: '${(v * 100).round()}%', style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y(v) - tp.height / 2));
    }

    final pts = [for (var i = 0; i < n; i++) Offset(xAt(i, n, size.width), y(values[i]))];

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, left + (size.width - left) * reveal, size.height));

    // Where the reader is looking.
    final px = pts[picked].dx;
    canvas.drawLine(
      Offset(px, y(1) - 4),
      Offset(px, y(0)),
      Paint()
        ..color = VG.foreground.withValues(alpha: 0.18)
        ..strokeWidth = 1,
    );

    final line = n > 1 ? _curve(pts) : null;
    if (line != null) {
      // A soft wash under the line, fading out toward zero.
      final area = Path.from(line)
        ..lineTo(pts.last.dx, y(0))
        ..lineTo(pts.first.dx, y(0))
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [VG.primary.withValues(alpha: 0.26), VG.primary.withValues(alpha: 0)],
          ).createShader(plot),
      );
    }

    // The 50% false-positive line: dashed, because it is a threshold; over the
    // wash, under the data line.
    final dash = Paint()
      ..color = VG.mutedForeground
      ..strokeWidth = 1.5;
    for (var dx = left; dx < size.width; dx += 10) {
      canvas.drawLine(Offset(dx, y(0.5)), Offset(math.min(dx + 6, size.width), y(0.5)), dash);
    }

    if (line != null) {
      // Blue above the threshold, amber wherever it dips under it.
      final split = (y(0.5) - plot.top) / plot.height;
      canvas.drawPath(
        line,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [VG.primary, VG.primary, VG.amber, VG.amber],
            stops: [0, split, split, 1],
          ).createShader(plot)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    // Detections under 50% are amber rings; the picked one is a solid dot.
    // Each sits on a ring of the card colour so it stays clear of the line.
    for (var i = 0; i < n; i++) {
      final isPicked = i == picked, isLow = values[i] < 0.5;
      if (!isPicked && !isLow) continue;
      final r = isPicked ? 5.5 : 4.5;
      canvas.drawCircle(pts[i], r + 2, Paint()..color = VG.card);
      if (isLow) {
        canvas.drawCircle(
          pts[i],
          r - 1,
          Paint()
            ..color = VG.amber
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      } else {
        canvas.drawCircle(pts[i], r, Paint()..color = VG.primary);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ConfidencePainter old) =>
      old.picked != picked ||
      old.reveal != reveal ||
      old.label != label ||
      old.values.length != values.length ||
      !List.generate(values.length, (i) => old.values[i] == values[i]).every((e) => e);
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
List<PerformanceMetric> buildPerformanceMetrics(EventStats stats, SystemStatus? status, PerformanceTargets t) {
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

  @override
  Widget build(BuildContext context) {
    final m = buildPerformanceMetrics(stats, status, targets);
    Widget pair(PerformanceMetric a, PerformanceMetric b) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _MetricGauge(a)),
          const SizedBox(width: 12),
          Expanded(child: _MetricGauge(b)),
        ],
      ),
    );
    return Column(children: [pair(m[0], m[1]), const SizedBox(height: 12), pair(m[2], m[3])]);
  }
}

Color _healthColor(MetricHealth h) => switch (h) {
  MetricHealth.good => VG.green,
  MetricHealth.warning => VG.amber,
  MetricHealth.critical => VG.red,
  MetricHealth.idle => VG.mutedForeground,
};

/// How full a metric's ring is: good sits low, warning in the middle,
/// critical near full, so the rings read at a glance.
double _healthFill(MetricHealth h) => switch (h) {
  MetricHealth.good => 0.35,
  MetricHealth.warning => 0.65,
  MetricHealth.critical => 0.92,
  MetricHealth.idle => 0.0,
};

class _MetricGauge extends StatelessWidget {
  const _MetricGauge(this.m);
  final PerformanceMetric m;

  @override
  Widget build(BuildContext context) {
    final color = _healthColor(m.health);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      decoration: BoxDecoration(
        color: VG.muted.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(VG.radius),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 86,
            height: 86,
            child: CustomPaint(
              painter: _RingPainter(_healthFill(m.health), color),
              child: Center(
                child: m.health == MetricHealth.idle
                    // Nothing running: say so instead of a lone dash.
                    ? const Icon(Icons.pause_rounded, size: 26, color: VG.mutedForeground)
                    : Padding(
                        padding: const EdgeInsets.all(12),
                        child: FittedBox(child: Text(m.current, style: VGText.figure.copyWith(fontSize: 19))),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(m.name, textAlign: TextAlign.center, style: VGText.rowTitle.copyWith(fontSize: 14.5)),
          const SizedBox(height: 2),
          Text('Target ${m.target}', textAlign: TextAlign.center, style: VGText.small),
          const SizedBox(height: 8),
          Pill(m.health == MetricHealth.idle ? 'No data' : titleCase(m.health.name), color: color),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fill, this.color);
  final double fill;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    const start = math.pi * 0.75; // a 270° gauge, open at the bottom
    const sweep = math.pi * 1.5;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.shortestSide / 2 - stroke / 2);
    final base = Paint()
      ..color = VG.secondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, base);
    if (fill > 0) canvas.drawArc(rect, start, sweep * fill, false, base..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fill != fill || old.color != color;
}
