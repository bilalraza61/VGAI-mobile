import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/connection_banner.dart';

/// Alerts nobody has closed yet: still active, or acknowledged but not
/// resolved. The bell shows this number until each alert is resolved.
int openAlertCount({required int active, required int acknowledged}) => active + acknowledged;

/// Total incidents according to the live feed, or null before it connects.
final liveTotalProvider = Provider<int?>(
  (ref) => ref.watch(liveProvider.select((s) => s.value?.snapshot?.recentEvents.total)),
);

/// Alerts someone has acknowledged but nobody has resolved yet, or null
/// while unknown (offline, or the live feed not connected). Recounted when a
/// new alert arrives, when the active count changes (acknowledge/resolve), and
/// every 30 s for changes made on the dashboard by other operators.
final acknowledgedCountProvider = FutureProvider.autoDispose<int?>((ref) async {
  final active = ref.watch(liveProvider.select((s) => s.value?.snapshot?.activeEvents.total));
  ref.watch(liveTotalProvider);
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  if (active == null) return null;
  try {
    return (await ref.watch(apiProvider).listIncidents(status: 'acknowledged', limit: 1)).total;
  } catch (_) {
    return null;
  }
});

/// Number on the bell: active alerts from the live feed plus acknowledged ones.
final openAlertsProvider = FutureProvider.autoDispose<int>((ref) async {
  final active = ref.watch(liveProvider.select((s) => s.value?.snapshot?.activeEvents.total));
  if (active == null) return 0;
  // Offline, the live count is the best we have.
  final acknowledged = await ref.watch(acknowledgedCountProvider.future) ?? 0;
  return openAlertCount(active: active, acknowledged: acknowledged);
});

/// Recent alerts for the notifications list, reloaded when a new one arrives.
final notificationsFeedProvider = FutureProvider.autoDispose<IncidentPage>((ref) {
  ref.watch(liveTotalProvider);
  return ref.watch(apiProvider).listIncidents(limit: 30);
});

/// Bell for the Home top bar, with a red badge for alerts not yet resolved.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openAlertsProvider).value ?? 0;

    return IconButton(
      tooltip: open == 0 ? 'Notifications' : '$open open alerts',
      onPressed: () => context.push('/notifications'),
      style: IconButton.styleFrom(
        backgroundColor: VG.card,
        side: const BorderSide(color: VG.secondary),
      ),
      icon: Badge(
        isLabelVisible: open > 0,
        label: Text(open > 99 ? '99+' : '$open'),
        child: Icon(open > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded, size: 22),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

enum NotificationShow { all, open, resolved }

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  NotificationShow _show = NotificationShow.all;

  /// Alert type to show, or null for every type.
  String? _type;

  int get _activeFilters => (_show == NotificationShow.all ? 0 : 1) + (_type == null ? 0 : 1);

  bool _matches(Incident e) {
    final typeOk = _type == null || e.eventType.toLowerCase().contains(_type!);
    final showOk = switch (_show) {
      NotificationShow.all => true,
      NotificationShow.open => e.status != 'resolved',
      NotificationShow.resolved => e.status == 'resolved',
    };
    return typeOk && showOk;
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<(NotificationShow, String?)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _FilterSheet(show: _show, type: _type),
    );
    if (result != null) {
      setState(() {
        _show = result.$1;
        _type = result.$2;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(notificationsFeedProvider);
    final page = feed.value;
    final offline = isOffline(ref);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Filter notifications',
            onPressed: _openFilters,
            icon: Badge(
              isLabelVisible: _activeFilters > 0,
              backgroundColor: VG.primary,
              textColor: VG.background,
              label: Text('$_activeFilters'),
              child: const Icon(Icons.tune_rounded),
            ),
          ),
          const SizedBox(width: 8),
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

    final shown = page.events.where(_matches).toList();
    if (shown.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 100),
            child: MessageView(
              icon: Icons.filter_alt_off_outlined,
              title: 'No alerts match these filters',
              message: 'Change or clear the filters to see more.',
            ),
          ),
          Center(
            child: TextButton(
              onPressed: () => setState(() {
                _show = NotificationShow.all;
                _type = null;
              }),
              child: const Text('Clear filters'),
            ),
          ),
        ],
      );
    }
    final open = shown.where((e) => e.status != 'resolved').toList();
    final closed = shown.where((e) => e.status == 'resolved').toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (offline) ...[const ConnectionBanner(), const SizedBox(height: 12)],
        if (open.isNotEmpty) ...[
          _Heading('Needs action', count: open.length),
          Panel(dividerIndent: 72, children: [for (final e in open) _NotificationTile(e, isNew: true)]),
          const SizedBox(height: 20),
        ],
        if (closed.isNotEmpty) ...[
          _Heading('Resolved', count: closed.length),
          Panel(dividerIndent: 72, children: [for (final e in closed) _NotificationTile(e, isNew: false)]),
        ],
        if (page.total > page.events.length)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: OutlinedButton(
              onPressed: () => context.go('/incidents?status=all'),
              child: Text('See all ${page.total} incidents'),
            ),
          ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.count});
  final String text;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
    child: Row(
      children: [
        Text(text, style: VGText.section.copyWith(fontSize: 16.5)),
        const SizedBox(width: 8),
        Text('$count', style: VGText.meta),
      ],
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

    return InkWell(
      onTap: () => context.push('/incident/${incident.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 16, 13),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isNew ? 0.16 : 0.08),
                shape: BoxShape.circle,
              ),
              child: Center(child: EventIcon(incident.eventType, color: color, size: 21)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${eventLabel(incident.eventType)} detected',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VGText.rowTitle.copyWith(color: isNew ? VG.foreground : VG.sidebarForeground),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${titleCase(incident.severity)} on ${incident.cameraId}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VGText.meta,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(timeAgo(incident.startTime), style: VGText.small),
                const SizedBox(height: 6),
                if (isNew) const RecDot(color: VG.primary, size: 8) else const SizedBox(height: 8),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Choose which alerts the list shows.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.show, required this.type});
  final NotificationShow show;
  final String? type;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late NotificationShow _show = widget.show;
  late String? _type = widget.type;

  static const _types = {'weapon': 'Weapon', 'fire': 'Fire', 'fall': 'Fall'};

  @override
  Widget build(BuildContext context) {
    Widget choice(String label, bool selected, VoidCallback onTap, {Widget? icon}) =>
        ChoiceChip(avatar: icon, label: Text(label), selected: selected, onSelected: (_) => setState(onTap));

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + sheetBottomInset(context)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Filter alerts', style: VGText.title),
          const SizedBox(height: 20),
          const Text('Show', style: VGText.rowTitle),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              choice('All', _show == NotificationShow.all, () => _show = NotificationShow.all),
              choice('Needs action', _show == NotificationShow.open, () => _show = NotificationShow.open),
              choice('Resolved', _show == NotificationShow.resolved, () => _show = NotificationShow.resolved),
            ],
          ),
          const SizedBox(height: 20),
          const Text('Alert type', style: VGText.rowTitle),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              choice('Any type', _type == null, () => _type = null),
              for (final e in _types.entries)
                choice(
                  e.value,
                  _type == e.key,
                  () => _type = e.key,
                  icon: EventIcon(e.key, size: 16, color: _type == e.key ? Colors.white : VG.mutedForeground),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, (NotificationShow.all, null)),
                  child: const Text('Clear'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, (_show, _type)),
                  child: const Text('Show alerts'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
