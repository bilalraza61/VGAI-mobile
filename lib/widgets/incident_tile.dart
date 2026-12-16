import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../models/models.dart';

/// One incident in a list: the alert type, its severity and its status. The
/// snapshot, camera, confidence and times are on the detail page.
class IncidentTile extends StatelessWidget {
  const IncidentTile(this.incident, {super.key});
  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final open = incident.status == 'active';

    return Material(
      color: VG.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VG.radius),
        side: BorderSide(color: open ? VG.red.withValues(alpha: 0.45) : VG.secondary),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/incident/${incident.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              _TypeBadge(incident: incident),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${eventLabel(incident.eventType)} detected',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, letterSpacing: -0.2),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [SeverityPill(incident.severity), StatusPill(incident.status)],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: VG.mutedForeground, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// The alert-type symbol on a tile tinted with the severity colour.
class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.incident});
  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(incident.severity);
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Center(child: EventIcon(incident.eventType, color: color, size: 24)),
    );
  }
}
