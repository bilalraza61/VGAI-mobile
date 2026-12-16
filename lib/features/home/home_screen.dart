import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth_controller.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/connection_banner.dart';
import '../../widgets/incident_tile.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final name = ref.watch(authProvider).displayName.split(' ').first;
    final snap = live.value?.snapshot;

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset('assets/branding/logo.png', width: 36, height: 36),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('VisionGuard AI', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            Text('Hello, $name',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: VG.mutedForeground)),
          ]),
        ]),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(liveProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            const ConnectionBanner(),
            if (snap == null && live.value?.error == null)
              const Padding(
                padding: EdgeInsets.only(top: 120),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (snap == null)
              const SizedBox.shrink()
            else ...[
              _ActiveAlertCard(active: snap.activeEvents),
              const SizedBox(height: 12),
              _StatGrid(snapshot: snap),
              const SizedBox(height: 20),
              _SectionHeader(
                title: 'Recent incidents',
                action: 'View all',
                onAction: () => context.go('/incidents'),
              ),
              if (snap.recentEvents.events.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: MessageView(icon: Icons.verified_user_outlined, title: 'No incidents yet'),
                )
              else
                for (final e in snap.recentEvents.events) ...[
                  IncidentTile(e),
                  const SizedBox(height: 8),
                ],
              if (snap.status != null) ...[
                const SizedBox(height: 12),
                _SectionHeader(title: 'System health'),
                _SystemCard(status: snap.status!),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Expanded(
          child: Text(title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]),
    );
  }
}

class _ActiveAlertCard extends StatelessWidget {
  const _ActiveAlertCard({required this.active});
  final IncidentPage active;

  @override
  Widget build(BuildContext context) {
    final count = active.total;
    final clear = count == 0;
    final color = clear ? VG.green : severityColor('critical');
    final latest = active.events.isEmpty ? null : active.events.first;

    return Card(
      color: color.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: clear ? null : () => context.go('/incidents?status=active'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Icon(clear ? Icons.verified_user : Icons.notifications_active, color: color, size: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  clear ? 'All clear' : '$count active ${count == 1 ? 'alert' : 'alerts'}',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800, color: color),
                ),
                const SizedBox(height: 2),
                Text(
                  latest == null
                      ? 'No unacknowledged incidents'
                      : 'Latest: ${eventLabel(latest.eventType)} on ${latest.cameraId}, '
                          '${timeAgo(latest.startTime)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ]),
            ),
            if (!clear) Icon(Icons.chevron_right, color: color),
          ]),
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.snapshot});
  final LiveSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final cams = snapshot.cameras;
    final online = cams.where((c) => c.isOnline).length;
    final sev = snapshot.stats.bySeverity;
    final tiles = [
      _Stat('Cameras online', '$online / ${cams.length}', Icons.videocam_outlined,
          Theme.of(context).colorScheme.primary),
      _Stat('Total incidents', '${snapshot.stats.totalEvents}', Icons.history,
          VG.purple),
      _Stat('Open critical', '${sev['critical'] ?? 0}', Icons.error_outline, severityColor('critical')),
      _Stat('Open high', '${sev['high'] ?? 0}', Icons.warning_amber, severityColor('high')),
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

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon, this.color);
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
            Row(children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ),
            ]),
            Text(value,
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _SystemCard extends StatelessWidget {
  const _SystemCard({required this.status});
  final SystemStatus status;

  Color _componentColor(String s) => switch (s) {
        'running' || 'healthy' => VG.green,
        'degraded' => VG.amber,
        'error' || 'unhealthy' => VG.red,
        _ => VG.mutedForeground,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mem = status.memoryTotalGb == 0 ? 0.0 : status.memoryUsedGb / status.memoryTotalGb;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Pill(titleCase(status.status), color: _componentColor(status.status)),
            const Spacer(),
            Text('Uptime ${uptime(status.uptimeSeconds)}', style: theme.textTheme.bodySmall),
          ]),
          const SizedBox(height: 14),
          _Meter(label: 'CPU', value: status.cpuUsage / 100, text: '${status.cpuUsage.round()}%'),
          const SizedBox(height: 10),
          _Meter(
            label: 'Memory',
            value: mem,
            text: '${status.memoryUsedGb.toStringAsFixed(1)} / '
                '${status.memoryTotalGb.toStringAsFixed(1)} GB',
          ),
          if (status.components.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in status.components)
                Pill(titleCase(c.name.replaceAll('_', ' ')),
                    color: _componentColor(c.status), icon: Icons.circle),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.value, required this.text});
  final String label;
  final double value;
  final String text;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    final color = v > 0.85
        ? severityColor('critical')
        : v > 0.65
            ? VG.amber
            : Theme.of(context).colorScheme.primary;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const Spacer(),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ]),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(value: v, minHeight: 6, color: color),
      ),
    ]);
  }
}
