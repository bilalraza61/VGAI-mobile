import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../cameras/live_view.dart';
import '../notifications/notifications_screen.dart';
import '../../widgets/camera_tile.dart';
import '../../widgets/connection_banner.dart';
import '../../widgets/incident_tile.dart';

/// How many of the newest incidents Home previews; the rest are on Incidents.
const homePreviewCount = 3;

/// The newest incidents for Home, reloaded whenever the live stream reports a
/// new one. The total comes with them for the "See all" button.
final homeFeedProvider = FutureProvider.autoDispose<IncidentPage>((ref) {
  ref.watch(liveProvider.select((s) => s.value?.snapshot?.recentEvents.total));
  return ref.watch(apiProvider).listIncidents(limit: homePreviewCount);
});

/// Home answers one question first: does anything need me right now? The
/// watch panel says so in big type and changes temperature with the answer
/// (cool blue when clear, warm red with open alerts). Cameras and the latest
/// log entries follow; the full log lives on the Incidents tab.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final snap = live.value?.snapshot;
    final feed = ref.watch(homeFeedProvider);
    final offline = isOffline(ref);
    final connected = live.value?.connected ?? false;
    final cams = liveFirst(snap?.cameras ?? const <CameraInfo>[]);
    final viewOff = ref.watch(liveViewOffProvider);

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
            const SliverToBoxAdapter(child: _TopBar()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              sliver: SliverToBoxAdapter(
                child: _WatchPanel(snapshot: snap, connected: connected, offline: offline),
              ),
            ),
            // Data on screen but the connection dropped: say so without hiding it.
            if (offline && feed.value != null)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(child: ConnectionBanner()),
              ),
            if (cams.isNotEmpty) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 26, 8, 0),
                sliver: SliverToBoxAdapter(
                  child: SectionTitle(
                    'Cameras',
                    trailing: '${cams.where((c) => c.isOnline).length} of ${cams.length} live',
                    onAction: () => context.go('/cameras'),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 118,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: cams.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => CameraTile(
                      cam: cams[i],
                      dense: true,
                      watching: !viewOff.contains(cams[i].id),
                      onTap: () => context.push('/camera/${Uri.encodeComponent(cams[i].id)}'),
                    ),
                  ),
                ),
              ),
            ],
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 26, 8, 0),
              sliver: SliverToBoxAdapter(
                child: SectionTitle(
                  'Latest alerts',
                  leading: connected ? const _LiveDot() : null,
                  onAction: () => context.go('/incidents?status=all'),
                ),
              ),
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
              ? MessageView(
                  icon: Icons.cloud_off,
                  title: "Couldn't load alerts",
                  message: 'Pull down to try again.',
                  onRetry: () => ref.invalidate(homeFeedProvider),
                )
              : const Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: Center(child: CircularProgressIndicator()),
                ),
        ),
      ];
    }
    if (page.events.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: MessageView(
            icon: Icons.verified_user_outlined,
            title: 'Nothing detected yet',
            message: 'Weapons, fire and falls show up here the moment a camera sees them.',
          ),
        ),
      ];
    }

    final latest = page.events.take(homePreviewCount).toList();
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverToBoxAdapter(child: IncidentLog(latest)),
      ),
      if (page.total > latest.length)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: TextButton(
              onPressed: () => context.go('/incidents?status=all'),
              child: Text('Show all ${page.total} incidents'),
            ),
          ),
        ),
    ];
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 12, 12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/branding/logo.png', width: 28, height: 28),
            ),
            const SizedBox(width: 10),
            Text('VisionGuard', style: VGText.section.copyWith(fontSize: 21, fontWeight: FontWeight.w700)),
            const Spacer(),
            const NotificationBell(),
          ],
        ),
      ),
    );
  }
}

/// The one thing to know right now: open alerts, all clear, or no connection.
/// Its glow carries the state's colour; the footer opens system health.
class _WatchPanel extends StatelessWidget {
  const _WatchPanel({required this.snapshot, required this.connected, required this.offline});
  final LiveSnapshot? snapshot;
  final bool connected;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final snap = snapshot;
    final active = snap?.activeEvents.total ?? 0;
    final cams = snap?.cameras ?? const <CameraInfo>[];
    final running = cams.where((c) => c.isOnline).length;

    final (Color color, String lamp, String headline, String detail) = snap == null
        ? offline
              ? (VG.amber, 'Offline', 'No connection', "Can't reach the VisionGuard server.")
              : (VG.mutedForeground, 'Connecting', 'Checking in', 'Getting the latest status.')
        : active == 0
        ? (
            VG.primary,
            connected ? 'Live' : 'Reconnecting',
            'All clear',
            cams.isEmpty ? 'No cameras added yet.' : 'Watching $running of ${cams.length} cameras.',
          )
        : (
            VG.red,
            connected ? 'Live' : 'Reconnecting',
            active == 1 ? '1 alert open' : '$active alerts open',
            'Someone needs to look at ${active == 1 ? 'it' : 'them'} now.',
          );
    final alarm = snap != null && active > 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: VG.card,
        borderRadius: BorderRadius.circular(VG.radiusHero),
        gradient: RadialGradient(
          center: const Alignment(0.9, -1.1),
          radius: 1.5,
          colors: [
            color.withValues(alpha: alarm ? 0.34 : 0.22),
            VG.card,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
            child: Row(
              children: [
                RecDot(color: snap == null ? color : (connected ? VG.green : VG.amber), size: 8),
                const SizedBox(width: 8),
                Text(
                  lamp,
                  style: VGText.meta.copyWith(color: VG.sidebarForeground, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
            child: Text(headline, style: VGText.hero.copyWith(color: alarm ? const Color(0xFFFFE3E0) : VG.foreground)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
            child: Text(detail, style: const TextStyle(fontSize: 15, color: VG.sidebarForeground, height: 1.35)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: alarm
                ? FilledButton.icon(
                    onPressed: () => context.go('/incidents?status=active'),
                    style: FilledButton.styleFrom(backgroundColor: VG.red, foregroundColor: Colors.white),
                    icon: const Icon(Icons.gpp_maybe_rounded, size: 20),
                    label: Text(active == 1 ? 'Review the alert' : 'Review $active alerts'),
                  )
                : const SizedBox.shrink(),
          ),
          if (snap?.status != null)
            InkWell(
              onTap: () => _showSystem(context, snap),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(VG.radiusHero)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 14, 16),
                child: Row(
                  children: [
                    const Icon(Icons.memory_rounded, size: 17, color: VG.mutedForeground),
                    const SizedBox(width: 8),
                    Text(
                      'System ${snap!.status!.status}',
                      style: const TextStyle(fontSize: 13.5, color: VG.sidebarForeground),
                    ),
                    const SizedBox(width: 12),
                    Text('CPU ${snap.status!.cpuUsage.round()}%', style: VGText.meta),
                    const Spacer(),
                    const Text(
                      'Details',
                      style: TextStyle(fontSize: 13.5, color: VG.primary, fontWeight: FontWeight.w600),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 20, color: VG.primary),
                  ],
                ),
              ),
            )
          else
            const SizedBox(height: 20),
        ],
      ),
    );
  }

  void _showSystem(BuildContext context, LiveSnapshot snap) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + sheetBottomInset(sheetContext)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('System health', style: VGText.title),
            const SizedBox(height: 16),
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
          '${stats.totalEvents} incidents recorded, ${stats.bySeverity['critical'] ?? 0} critical still open.',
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
