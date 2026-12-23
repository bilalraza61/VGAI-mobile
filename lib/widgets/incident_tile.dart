import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../models/models.dart';

/// One entry in the incident log: what was detected, on which camera, its
/// state, and when. Meant to sit in a [Panel] with other entries; open ones
/// carry a warm severity rail on the left so they stand out from the calm list.
class IncidentTile extends StatelessWidget {
  const IncidentTile(this.incident, {super.key});
  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(incident.severity);
    final open = !incident.isResolved;

    return InkWell(
      onTap: () => context.push('/incident/${incident.id}'),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: open ? color : Colors.transparent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 13, 14, 13),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: open ? 0.16 : 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: EventIcon(
                          incident.eventType,
                          color: open ? color : color.withValues(alpha: 0.7),
                          size: 21,
                        ),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${eventLabel(incident.eventType)} detected',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: VGText.rowTitle.copyWith(color: open ? VG.foreground : VG.sidebarForeground),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SeverityPill(incident.severity),
                              StatusPill(incident.status),
                              Text(incident.cameraId, style: VGText.small),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          clockTime(incident.startTime),
                          style: VGText.meta.copyWith(
                            fontFamily: VG.display,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: VG.sidebarForeground,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(timeAgo(incident.startTime), style: VGText.small),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A run of incidents as one grouped log panel.
class IncidentLog extends StatelessWidget {
  const IncidentLog(this.incidents, {super.key});
  final List<Incident> incidents;

  @override
  Widget build(BuildContext context) =>
      Panel(dividerIndent: 73, children: [for (final e in incidents) IncidentTile(e)]);
}

/// One incident as a card for the Incidents list: what was detected, the
/// camera and time, and the confidence on the left; severity top right and
/// status bottom right, so both read in one glance down the list.
class IncidentCard extends StatelessWidget {
  const IncidentCard(this.incident, {super.key});
  final Incident incident;

  static final _time = DateFormat('h:mm a');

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
                        Text(_time.format(incident.startTime), style: VGText.meta),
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
