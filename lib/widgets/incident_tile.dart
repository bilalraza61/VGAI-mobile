import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../models/models.dart';

/// One incident in a list: type icon, title, severity, camera, confidence,
/// status and age. The title gets its own line so it is never cut short by
/// the badges.
class IncidentTile extends StatelessWidget {
  const IncidentTile(this.incident, {super.key});
  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = severityColor(incident.severity);
    final muted = theme.textTheme.bodySmall?.copyWith(color: VG.mutedForeground);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/incident/${incident.id}'),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Severity stripe, like the dashboard's coloured incident rows.
            Container(width: 3, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: Row(children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(eventIcon(incident.eventType), color: color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${eventLabel(incident.eventType)} detected',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Row(children: [
                        SeverityPill(incident.severity),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${incident.cameraId} · ${percent(incident.confidence)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: muted,
                          ),
                        ),
                      ]),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      StatusPill(incident.status),
                      const SizedBox(height: 6),
                      Text(timeAgo(incident.startTime), style: muted),
                    ],
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
