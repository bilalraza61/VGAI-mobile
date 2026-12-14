import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../models/models.dart';

class IncidentTile extends StatelessWidget {
  const IncidentTile(this.incident, {super.key});
  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = severityColor(incident.severity);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/incident/${incident.id}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(eventIcon(incident.eventType), color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text('${eventLabel(incident.eventType)} detected',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  SeverityPill(incident.severity),
                ]),
                const SizedBox(height: 4),
                Text(
                  '${incident.cameraId} · ${percent(incident.confidence)} · ${timeAgo(incident.startTime)}',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            StatusPill(incident.status),
          ]),
        ),
      ),
    );
  }
}
