import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/providers.dart';
import '../core/ui.dart';
import '../models/models.dart';

/// One incident in a list: the evidence snapshot, the alert type, its severity
/// and its status. Camera, confidence and times are on the detail page.
class IncidentTile extends ConsumerWidget {
  const IncidentTile(this.incident, {super.key});
  final Incident incident;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              _Thumbnail(incident: incident),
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

/// Evidence frame with the alert-type icon in the corner; falls back to a
/// tinted icon when the snapshot is missing or still being written.
class _Thumbnail extends ConsumerWidget {
  const _Thumbnail({required this.incident});
  final Incident incident;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(apiProvider);
    final url = api.resolveUrl(incident.snapshotUrl);
    final color = severityColor(incident.severity);
    final fallback = ColoredBox(
      color: color.withValues(alpha: 0.12),
      child: Icon(eventIcon(incident.eventType), color: color, size: 26),
    );

    return SizedBox(
      width: 84,
      height: 60,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url == null)
              fallback
            else
              CachedNetworkImage(
                imageUrl: url,
                httpHeaders: api.mediaHeaders(url),
                fit: BoxFit.cover,
                memCacheWidth: 252,
                fadeInDuration: const Duration(milliseconds: 150),
                placeholder: (_, _) => const ColoredBox(color: VG.muted),
                errorWidget: (_, _, _) => fallback,
              ),
            if (url != null)
              Positioned(
                left: 4,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
                  child: Icon(eventIcon(incident.eventType), color: Colors.white, size: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
