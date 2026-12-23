import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../models/models.dart';

/// A short list of incidents as cards, e.g. the latest alerts on Home or the
/// recent incidents on a camera page. Same cards as the Incidents list.
class IncidentLog extends StatelessWidget {
  const IncidentLog(this.incidents, {super.key});
  final List<Incident> incidents;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, e) in incidents.indexed) ...[if (i > 0) const SizedBox(height: 10), IncidentCard(e)],
    ],
  );
}

/// One incident as a card for the Incidents list: what was detected, the
/// camera and time, and the confidence on the left; severity top right and
/// status bottom right, so both read in one glance down the list.
class IncidentCard extends StatelessWidget {
  const IncidentCard(this.incident, {super.key});
  final Incident incident;

  static final _time = DateFormat('h:mm a');
  static final _dated = DateFormat('d MMM, h:mm a');

  /// Time alone for today; the date as well for anything older.
  static String _when(DateTime t) => dayLabel(t) == 'Today' ? _time.format(t) : _dated.format(t);

  @override
  Widget build(BuildContext context) {
    final color = severityColor(incident.severity);
    final open = !incident.isResolved;
    final status = statusColor(incident.status);

    return Material(
      color: VG.card,
      borderRadius: BorderRadius.circular(VG.radius + 2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/incident/${incident.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: open ? 0.16 : 0.09),
                  shape: BoxShape.circle,
                ),
                child: Center(child: EventIcon(incident.eventType, color: color, size: 22)),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${eventLabel(incident.eventType)} detected',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VGText.rowTitle.copyWith(fontSize: 16),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SeverityPill(incident.severity),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.videocam_outlined, size: 14, color: VG.mutedForeground),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            incident.cameraId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VGText.meta,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(Icons.schedule_rounded, size: 14, color: VG.mutedForeground),
                        const SizedBox(width: 5),
                        Text(_when(incident.startTime), style: VGText.meta),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text('Confidence ', style: VGText.meta),
                        Text(
                          percent(incident.confidence),
                          style: VGText.meta.copyWith(color: VG.foreground, fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        Icon(
                          switch (incident.status) {
                            'resolved' => Icons.check_circle_rounded,
                            'acknowledged' => Icons.visibility_rounded,
                            _ => Icons.error_rounded,
                          },
                          size: 15,
                          color: status,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          titleCase(incident.status),
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: status),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: VG.mutedForeground),
            ],
          ),
        ),
      ),
    );
  }
}
