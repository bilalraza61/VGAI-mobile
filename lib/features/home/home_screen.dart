import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/connection_banner.dart';
import '../../widgets/incident_tile.dart';

/// The latest incidents for the home feed. The live stream only carries the
/// five newest, so this loads a longer list and reloads whenever the stream
/// reports a new incident.
final homeFeedProvider = FutureProvider.autoDispose<IncidentPage>((ref) {
  ref.watch(liveProvider.select((s) => s.value?.snapshot?.recentEvents.total));
  return ref.watch(apiProvider).listIncidents(limit: 30);
});

/// Home: one clear status headline, then the live incident feed. Counts,
/// system health and incident details are a tap away instead of on screen.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final snap = live.value?.snapshot;
    final feed = ref.watch(homeFeedProvider);
    final offline = isOffline(ref);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(liveProvider);
          ref.invalidate(homeFeedProvider);
          await ref.read(homeFeedProvider.future);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _StatusHeader(
                snapshot: snap,
                connected: live.value?.connected ?? false,
                offline: offline,
              ),
            ),
            // Data on screen but the connection dropped: say so without hiding it.
            if (offline && feed.value != null)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(child: ConnectionBanner()),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    const _LiveDot(),
                    const SizedBox(width: 8),
                    const Text('Live feed', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    TextButton(onPressed: () => context.go('/incidents'), child: const Text('View all')),
                  ],
                ),
              ),
            ),
            ..._feed(context, ref, feed, offline),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  List<Widget> _feed(BuildContext context, WidgetRef ref, AsyncValue<IncidentPage> feed, bool offline) {
    final page = feed.value;
    if (page == null && (offline || (feed.hasError && isConnectionError(feed.error!)))) {
      return [
        SliverToBoxAdapter(
          child: OfflineView(compact: true, onRetry: () => ref.invalidate(homeFeedProvider)),
        ),
      ];
    }
    if (page == null) {
      return [
        SliverToBoxAdapter(
          child: feed.hasError
              ? const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: MessageView(icon: Icons.cloud_off, title: 'Could not load incidents'),
                )
              : const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(child: CircularProgressIndicator()),
                ),
        ),
      ];
    }
    if (page.events.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 40),
            child: MessageView(
              icon: Icons.verified_user_outlined,
              title: 'No incidents yet',
              message: 'New detections appear here as they happen.',
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.separated(
          itemCount: page.events.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, i) => IncidentTile(page.events[i]),
        ),
      ),
      if (page.total > page.events.length)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: OutlinedButton(
              onPressed: () => context.go('/incidents'),
              child: Text('See all ${page.total} incidents'),
            ),
          ),
        ),
    ];
  }
}

/// High-contrast summary: the one number that matters (open alerts), and a
/// single line about the system that opens the details when tapped.
class _StatusHeader extends ConsumerWidget {
  const _StatusHeader({required this.snapshot, required this.connected, required this.offline});
  final LiveSnapshot? snapshot;
  final bool connected;
  final bool offline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(authProvider).displayName.split(' ').first;
    final active = snapshot?.activeEvents.total ?? 0;
    final clear = active == 0;
    final accent = snapshot == null ? (offline ? VG.amber : VG.mutedForeground) : (clear ? VG.green : VG.red);
    final cams = snapshot?.cameras ?? const <CameraInfo>[];
    final running = cams.where((c) => c.isOnline).length;

    return Container(
      decoration: const BoxDecoration(
        color: VG.sidebar,
        border: Border(bottom: BorderSide(color: VG.secondary)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset('assets/branding/logo.png', width: 30, height: 30),
                  ),
                  const SizedBox(width: 10),
                  const Text('VisionGuard AI', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('Hi, $name', style: const TextStyle(color: VG.mutedForeground, fontSize: 13)),
                ],
              ),
              const SizedBox(height: 26),
              InkWell(
                borderRadius: BorderRadius.circular(VG.radius),
                onTap: clear || snapshot == null ? null : () => context.go('/incidents?status=active'),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (snapshot == null)
                      Icon(offline ? Icons.cloud_off_rounded : Icons.sync, color: accent, size: 44)
                    else if (clear)
                      Icon(Icons.verified_user, color: accent, size: 44)
                    else
                      Text(
                        '$active',
                        style: TextStyle(
                          color: accent,
                          fontSize: 56,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          snapshot == null
                              ? (offline ? 'Offline' : 'Connecting…')
                              : clear
                              ? 'All clear'
                              : active == 1
                              ? 'active alert'
                              : 'active alerts',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.1),
                        ),
                      ),
                    ),
                    if (!clear && snapshot != null)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Icon(Icons.arrow_forward, color: VG.mutedForeground),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: snapshot?.status == null ? null : () => _showSystem(context, snapshot!),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 8,
                        color: connected ? VG.green : (offline ? VG.amber : VG.mutedForeground),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        connected
                            ? 'System online · $running of ${cams.length} cameras running'
                            : offline
                            ? "Can't reach the server · retrying"
                            : 'Connecting to the server…',
                        style: const TextStyle(color: VG.sidebarForeground, fontSize: 13.5),
                      ),
                      if (snapshot?.status != null) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down, size: 18, color: VG.mutedForeground),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSystem(BuildContext context, LiveSnapshot snap) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('System health', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            _SystemDetails(status: snap.status!, snapshot: snap),
          ],
        ),
      ),
    );
  }
}

/// Pulsing green dot next to "Live feed".
class _LiveDot extends StatefulWidget {
  const _LiveDot();
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
    child: Container(
      width: 9,
      height: 9,
      decoration: const BoxDecoration(color: VG.red, shape: BoxShape.circle),
    ),
  );
}

class _SystemDetails extends StatelessWidget {
  const _SystemDetails({required this.status, required this.snapshot});
  final SystemStatus status;
  final LiveSnapshot snapshot;

  Color _componentColor(String s) => switch (s) {
    'running' || 'healthy' => VG.green,
    'degraded' => VG.amber,
    'error' || 'unhealthy' => VG.red,
    _ => VG.mutedForeground,
  };

  @override
  Widget build(BuildContext context) {
    final mem = status.memoryTotalGb == 0 ? 0.0 : status.memoryUsedGb / status.memoryTotalGb;
    final stats = snapshot.stats;
    final muted = const TextStyle(color: VG.mutedForeground, fontSize: 13);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Pill(titleCase(status.status), color: _componentColor(status.status)),
            const Spacer(),
            Text('Uptime ${uptime(status.uptimeSeconds)}', style: muted),
          ],
        ),
        const SizedBox(height: 16),
        _Meter(label: 'CPU', value: status.cpuUsage / 100, text: '${status.cpuUsage.round()}%'),
        const SizedBox(height: 12),
        _Meter(
          label: 'Memory',
          value: mem,
          text: '${status.memoryUsedGb.toStringAsFixed(1)} / ${status.memoryTotalGb.toStringAsFixed(1)} GB',
        ),
        const SizedBox(height: 16),
        Text(
          '${stats.totalEvents} incidents in total · ${stats.bySeverity['critical'] ?? 0} critical open',
          style: muted,
        ),
        if (status.components.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in status.components)
                Pill(
                  titleCase(c.name.replaceAll('_', ' ')),
                  color: _componentColor(c.status),
                  icon: Icons.circle,
                ),
            ],
          ),
        ],
      ],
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
        ? VG.red
        : v > 0.65
        ? VG.amber
        : VG.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            const Spacer(),
            Text(text, style: const TextStyle(fontSize: 13, color: VG.mutedForeground)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: v, minHeight: 6, color: color),
        ),
      ],
    );
  }
}
