import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/connection_banner.dart';

const _seenTotalKey = 'notifications_seen_total';

/// New alerts since the user last opened notifications. A shrinking total
/// (incidents deleted) never counts as negative.
int unreadCount({required int total, required int? seen}) {
  if (seen == null) return 0;
  return (total - seen).clamp(0, total);
}

/// The incident total at the moment the user last opened notifications,
/// kept on the device. Null until the app first sees the live total.
class SeenTotalNotifier extends Notifier<int?> {
  @override
  int? build() {
    // First run: start counting from now instead of flagging every past alert.
    ref.listen(liveTotalProvider, (_, total) {
      if (total == null) return;
      Future.microtask(() {
        if (state == null) markSeen(total);
      });
    }, fireImmediately: true);
    return ref.watch(prefsProvider).getInt(_seenTotalKey);
  }

  Future<void> markSeen(int total) async {
    if (state == total) return;
    state = total;
    await ref.read(prefsProvider).setInt(_seenTotalKey, total);
  }
}

final seenTotalProvider = NotifierProvider<SeenTotalNotifier, int?>(SeenTotalNotifier.new);

/// Total incidents according to the live feed, or null before it connects.
final liveTotalProvider = Provider<int?>(
  (ref) => ref.watch(liveProvider.select((s) => s.value?.snapshot?.recentEvents.total)),
);

final unreadNotificationsProvider = Provider<int>((ref) {
  final total = ref.watch(liveTotalProvider);
  if (total == null) return 0;
  return unreadCount(total: total, seen: ref.watch(seenTotalProvider));
});

/// Recent alerts for the notifications list, reloaded when a new one arrives.
final notificationsFeedProvider = FutureProvider.autoDispose<IncidentPage>((ref) {
  ref.watch(liveTotalProvider);
  return ref.watch(apiProvider).listIncidents(limit: 30);
});

/// Bell for the Home top bar, with a red badge for unseen alerts.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider);

    return IconButton(
      tooltip: unread == 0 ? 'Notifications' : '$unread new notifications',
      onPressed: () => context.push('/notifications'),
      style: IconButton.styleFrom(
        backgroundColor: VG.card,
        side: const BorderSide(color: VG.secondary),
      ),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: Icon(unread > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 22),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// How many alerts were new when the screen opened; they stay highlighted
  /// while it is open even though the badge is cleared straight away.
  late final int _newOnOpen = ref.read(unreadNotificationsProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _markSeen());
  }

  void _markSeen() {
    final total = ref.read(liveTotalProvider);
    if (total != null) ref.read(seenTotalProvider.notifier).markSeen(total);
  }

  @override
  Widget build(BuildContext context) {
    // Alerts arriving while the screen is open are seen as they appear.
    ref.listen(liveTotalProvider, (_, _) => _markSeen());
    final feed = ref.watch(notificationsFeedProvider);
    final page = feed.value;
    final offline = isOffline(ref);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Notification settings',
            onPressed: () => context.go('/settings'),
            icon: const Icon(Icons.tune_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsFeedProvider);
          await ref.read(notificationsFeedProvider.future);
        },
        child: _body(page, feed, offline),
      ),
    );
  }

  Widget _body(IncidentPage? page, AsyncValue<IncidentPage> feed, bool offline) {
    if (page == null) {
      final Widget child;
      if (offline || (feed.hasError && isConnectionError(feed.error!))) {
        child = OfflineView(compact: true, onRetry: () => ref.invalidate(notificationsFeedProvider));
      } else if (feed.hasError) {
        child = MessageView(
          icon: Icons.cloud_off,
          title: 'Could not load notifications',
          message: describeError(feed.error!),
          onRetry: () => ref.invalidate(notificationsFeedProvider),
        );
      } else {
        child = const Padding(
          padding: EdgeInsets.only(top: 120),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return ListView(padding: const EdgeInsets.all(16), children: [child]);
    }
    if (page.events.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.only(top: 120),
            child: MessageView(
              icon: Icons.notifications_off_outlined,
              title: "You're all caught up",
              message: 'Alerts for weapons, falls and fire will appear here.',
            ),
          ),
        ],
      );
    }

    final fresh = _newOnOpen.clamp(0, page.events.length);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (offline) ...[const ConnectionBanner(), const SizedBox(height: 12)],
        if (fresh > 0) ...[
          const _Heading('New'),
          for (final e in page.events.take(fresh)) _NotificationTile(e, isNew: true),
          const SizedBox(height: 12),
        ],
        _Heading(fresh > 0 ? 'Earlier' : 'Recent'),
        for (final e in page.events.skip(fresh)) _NotificationTile(e, isNew: false),
        if (page.total > page.events.length)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(
              onPressed: () => context.go('/incidents'),
              child: Text('See all ${page.total} incidents'),
            ),
          ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(color: VG.mutedForeground, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1),
    ),
  );
}

/// One alert as a notification: what, where and when. Tapping opens it.
class _NotificationTile extends StatelessWidget {
  const _NotificationTile(this.incident, {required this.isNew});
  final Incident incident;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(incident.severity);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isNew ? VG.primary.withValues(alpha: 0.08) : VG.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VG.radius),
          side: BorderSide(color: isNew ? VG.primary.withValues(alpha: 0.35) : VG.secondary),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/incident/${incident.id}'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(child: EventIcon(incident.eventType, color: color, size: 22)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${titleCase(incident.severity)} · ${eventLabel(incident.eventType)} detected',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: isNew ? FontWeight.w700 : FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${incident.cameraId} · ${timeAgo(incident.startTime)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: VG.mutedForeground, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (isNew)
                  Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: const BoxDecoration(color: VG.primary, shape: BoxShape.circle),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
