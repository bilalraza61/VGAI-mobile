import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/camera_tile.dart';
import '../../widgets/connection_banner.dart';
import '../../widgets/incident_tile.dart';

/// The latest incidents for the home feed. The live stream only carries the
/// five newest, so this loads a longer list and reloads whenever the stream
/// reports a new incident.
final homeFeedProvider = FutureProvider.autoDispose<IncidentPage>((ref) {
  ref.watch(liveProvider.select((s) => s.value?.snapshot?.recentEvents.total));
  return ref.watch(apiProvider).listIncidents(limit: 30);
});

/// Home, laid out like a surveillance app: a status card that says whether
/// anything needs attention, the cameras, then the activity feed by day.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final snap = live.value?.snapshot;
    final feed = ref.watch(homeFeedProvider);
    final offline = isOffline(ref);
    final connected = live.value?.connected ?? false;
    final cams = snap?.cameras ?? const <CameraInfo>[];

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
              child: _TopBar(connected: connected, offline: offline),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverToBoxAdapter(
                child: _StatusCard(snapshot: snap, connected: connected, offline: offline),
              ),
            ),
            // Data on screen but the connection dropped: say so without hiding it.
            if (offline && feed.value != null)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(child: ConnectionBanner()),
              ),
            if (cams.isNotEmpty) ...[
              _SectionHeader(
                title: 'Cameras',
                trailing: '${cams.where((c) => c.isOnline).length}/${cams.length} live',
                onMore: () => context.go('/cameras'),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 124,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: cams.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => CameraTile(
                      cam: cams[i],
                      dense: true,
                      onTap: () => context.push('/camera/${Uri.encodeComponent(cams[i].id)}'),
                    ),
                  ),
                ),
              ),
            ],
            _SectionHeader(
              title: 'Activity',
              leading: connected ? const _LiveDot() : null,
              onMore: () => context.go('/incidents'),
            ),
            ..._feed(context, ref, feed, offline),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ],
        ),
      ),
    );
  }

  List<Widget> _feed(BuildContext context, WidgetRef ref, AsyncValue<IncidentPage> feed, bool offline) {
    final page = feed.value;
    if (page == null && (offline || (feed.hasError && isConnectionError(feed.error!)))) {
      return [SliverToBoxAdapter(child: OfflineView(compact: true, onRetry: () => ref.invalidate(homeFeedProvider)))];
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
                  padding: EdgeInsets.only(top: 60),
                  child: Center(child: CircularProgressIndicator()),
                ),
        ),
      ];
    }
    if (page.events.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 32),
            child: MessageView(
              icon: Icons.verified_user_outlined,
              title: 'No activity yet',
              message: 'Detections appear here the moment they happen.',
            ),
          ),
        ),
      ];
    }

    // Day headings between incidents, as in camera apps' event timelines.
    final rows = <Object>[];
    String? day;
    for (final e in page.events) {
      final label = dayLabel(e.startTime);
      if (label != day) {
        rows.add(label);
        day = label;
      }
      rows.add(e);
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (_, i) {
            final row = rows[i];
            if (row is String) {
              return Padding(
                padding: EdgeInsets.fromLTRB(4, i == 0 ? 0 : 14, 4, 8),
                child: Text(
                  row.toUpperCase(),
                  style: const TextStyle(
                    color: VG.mutedForeground,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              );
            }
            return Padding(padding: const EdgeInsets.only(bottom: 8), child: IncidentTile(row as Incident));
          },
        ),
      ),
      if (page.total > page.events.length)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: OutlinedButton(
              onPressed: () => context.go('/incidents'),
              child: Text('See all ${page.total} incidents'),
            ),
          ),
        ),
    ];
  }
}

/// "Today", "Yesterday", or the date.
String dayLabel(DateTime t, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final d = DateUtils.dateOnly(t);
  final diff = today.difference(d).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (d.year == today.year) return DateFormat('EEEE, d MMM').format(d);
  return DateFormat('d MMM yyyy').format(d);
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.connected, required this.offline});
  final bool connected;
  final bool offline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(authProvider).displayName.trim();
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    final (label, color) = connected
        ? ('Live', VG.green)
        : offline
        ? ('Offline', VG.amber)
        : ('Connecting', VG.mutedForeground);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/branding/logo.png', width: 30, height: 30),
            ),
            const SizedBox(width: 10),
            const Text('VisionGuard', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 7, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.go('/settings'),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: VG.accent,
                child: Text(
                  initial,
                  style: const TextStyle(color: VG.foreground, fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one thing to know right now: open alerts, all clear, or no connection.
/// The footer line opens system health.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.snapshot, required this.connected, required this.offline});
  final LiveSnapshot? snapshot;
  final bool connected;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final snap = snapshot;
    final active = snap?.activeEvents.total ?? 0;
    final cams = snap?.cameras ?? const <CameraInfo>[];
    final running = cams.where((c) => c.isOnline).length;

    final (Color color, IconData icon, String title, String subtitle) = snap == null
        ? offline
              ? (VG.amber, Icons.cloud_off_rounded, 'Offline', "Can't reach the VisionGuard server")
              : (VG.mutedForeground, Icons.sync, 'Connecting…', 'Getting the latest status')
        : active == 0
        ? (
            VG.green,
            Icons.verified_user_rounded,
            'All clear',
            cams.isEmpty ? 'No cameras added yet' : 'Watching $running of ${cams.length} cameras',
          )
        : (
            VG.red,
            Icons.gpp_maybe_rounded,
            active == 1 ? '1 active alert' : '$active active alerts',
            'Tap to review and respond',
          );

    final onTap = snap != null && active > 0 ? () => context.go('/incidents?status=active') : null;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.20), color.withValues(alpha: 0.04)],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            InkWell(
              onTap: onTap,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 14, 16),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: color.withValues(alpha: 0.18), shape: BoxShape.circle),
                      child: Icon(icon, color: color, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                          ),
                          const SizedBox(height: 3),
                          Text(subtitle, style: const TextStyle(color: VG.sidebarForeground, fontSize: 13.5)),
                        ],
                      ),
                    ),
                    if (onTap != null) Icon(Icons.arrow_forward_ios_rounded, size: 16, color: color),
                  ],
                ),
              ),
            ),
            if (snap?.status != null) ...[
              Divider(height: 1, color: color.withValues(alpha: 0.2)),
              InkWell(
                onTap: () => _showSystem(context, snap),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 11, 14, 11),
                  child: Row(
                    children: [
                      const Icon(Icons.dns_outlined, size: 16, color: VG.mutedForeground),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'System ${snap!.status!.status} · CPU ${snap.status!.cpuUsage.round()}%',
                          style: const TextStyle(color: VG.sidebarForeground, fontSize: 13),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_up_rounded, size: 20, color: VG.mutedForeground),
                    ],
                  ),
                ),
              ),
            ],
          ],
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.leading, this.trailing, this.onMore});
  final String title;
  final Widget? leading;
  final String? trailing;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 22, 8, 8),
      sliver: SliverToBoxAdapter(
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Text(trailing!, style: const TextStyle(color: VG.mutedForeground, fontSize: 13)),
            ],
            const Spacer(),
            if (onMore != null)
              TextButton(
                onPressed: onMore,
                style: TextButton.styleFrom(foregroundColor: VG.sidebarForeground),
                child: const Text('See all'),
              ),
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
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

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
                Pill(titleCase(c.name.replaceAll('_', ' ')), color: _componentColor(c.status), icon: Icons.circle),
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
