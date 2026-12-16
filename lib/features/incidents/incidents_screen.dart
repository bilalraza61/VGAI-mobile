import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/connection_banner.dart';
import '../../widgets/incident_tile.dart';

class IncidentsScreen extends ConsumerStatefulWidget {
  const IncidentsScreen({super.key, this.initialStatus});
  final String? initialStatus;

  @override
  ConsumerState<IncidentsScreen> createState() => _IncidentsScreenState();
}

class _IncidentsScreenState extends ConsumerState<IncidentsScreen> {
  static const pageSize = 20;

  String? _status;
  String? _severity;
  String? _type;
  String? _period;

  /// Zero-based page shown.
  int _page = 0;
  List<Incident> _items = const [];
  int _total = 0;
  bool _loading = false;
  String? _error;
  bool _offline = false;
  final _scroll = ScrollController();

  /// Ignores answers to requests that were overtaken by a newer one.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    _reload();
  }

  @override
  void didUpdateWidget(IncidentsScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialStatus != old.initialStatus) {
      _status = widget.initialStatus;
      _reload();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Back to the first page, for new filters or a pull to refresh.
  Future<void> _reload() => _goTo(0);

  Future<void> _goTo(int page) async {
    final request = ++_request;
    setState(() {
      _page = page;
      _loading = true;
      _error = null;
      _offline = false;
    });
    try {
      final result = await ref
          .read(apiProvider)
          .listIncidents(
            limit: pageSize,
            offset: page * pageSize,
            status: _status,
            severity: _severity,
            eventType: _type,
            timePeriod: _period,
          );
      if (!mounted || request != _request) return;
      final pages = pageCount(result.total, pageSize);
      // The list shrank (resolved elsewhere, new filter): show the last page that exists.
      if (result.events.isEmpty && page > 0 && page >= pages) {
        _goTo(pages - 1);
        return;
      }
      setState(() {
        _items = result.events;
        _total = result.total;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (e) {
      if (mounted && request == _request) {
        setState(() {
          _error = describeError(e);
          _offline = isConnectionError(e);
        });
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // New incidents arrive at the top: refresh the page being viewed.
    ref.listen(liveProvider, (prev, next) {
      final before = prev?.value?.snapshot?.recentEvents.total;
      final after = next.value?.snapshot?.recentEvents.total;
      if (before != null && after != null && after > before && !_loading) _goTo(_page);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Incidents')),
      body: Column(
        children: [
          _filters(),
          if (_loading && _items.isNotEmpty) const LinearProgressIndicator(minHeight: 2),
          if (_items.isNotEmpty && isOffline(ref))
            const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 0), child: ConnectionBanner()),
          Expanded(child: _list()),
          if (_total > 0)
            _Pager(page: _page, pageSize: pageSize, total: _total, busy: _loading, onPage: _goTo),
        ],
      ),
    );
  }

  Widget _filters() {
    Widget chip(String label, String? value) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: _status == value,
        onSelected: (_) {
          setState(() => _status = value);
          _reload();
        },
      ),
    );

    // A bordered header so the list clearly scrolls underneath it.
    return Container(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      decoration: const BoxDecoration(
        color: VG.background,
        border: Border(bottom: BorderSide(color: VG.secondary)),
      ),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                chip('All', null),
                chip('Active', 'active'),
                chip('Acknowledged', 'acknowledged'),
                chip('Resolved', 'resolved'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _menu('Severity', _severity, const {
                  'critical': 'Critical',
                  'high': 'High',
                  'medium': 'Medium',
                  'low': 'Low',
                }, (v) => _severity = v),
                _menu('Type', _type, const {
                  'weapon': 'Weapon',
                  'fire': 'Fire',
                  'fall': 'Fall',
                }, (v) => _type = v),
                _menu('Period', _period, const {
                  '24h': 'Last 24 h',
                  '7days': 'Last 7 days',
                  '30days': 'Last 30 days',
                }, (v) => _period = v),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _menu(String label, String? value, Map<String, String> options, void Function(String?) set) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: PopupMenuButton<String>(
        onSelected: (v) {
          setState(() => set(v.isEmpty ? null : v));
          _reload();
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: '', child: Text('Any ${label.toLowerCase()}')),
          for (final e in options.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
        ],
        child: _FilterButton(label: value == null ? label : options[value]!, active: value != null),
      ),
    );
  }

  Widget _list() {
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty && _offline) {
      return OfflineView(onRetry: () => _goTo(_page));
    }
    if (_items.isEmpty && _error != null) {
      return MessageView(
        icon: Icons.cloud_off,
        title: 'Could not load incidents',
        message: _error,
        onRetry: () => _goTo(_page),
      );
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          children: const [
            SizedBox(height: 80),
            MessageView(icon: Icons.inbox_outlined, title: 'No incidents match these filters'),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) => IncidentTile(_items[i]),
      ),
    );
  }
}

/// Number of pages for [total] items, at least 1.
int pageCount(int total, int pageSize) => total <= 0 ? 1 : (total + pageSize - 1) ~/ pageSize;

/// "21–40 of 81" for zero-based [page].
String pageRangeLabel(int page, int pageSize, int total) {
  if (total <= 0) return '0 of 0';
  final from = page * pageSize + 1;
  final to = ((page + 1) * pageSize).clamp(from, total);
  return '$from–$to of $total';
}

/// Page controls, like the dashboard's: the range shown, the page number,
/// and previous / next buttons.
class _Pager extends StatelessWidget {
  const _Pager({
    required this.page,
    required this.pageSize,
    required this.total,
    required this.busy,
    required this.onPage,
  });
  final int page;
  final int pageSize;
  final int total;
  final bool busy;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final pages = pageCount(total, pageSize);
    final canBack = page > 0 && !busy;
    final canNext = page < pages - 1 && !busy;
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: VG.mutedForeground);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      decoration: const BoxDecoration(
        color: VG.background,
        border: Border(top: BorderSide(color: VG.secondary)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  pageRangeLabel(page, pageSize, total),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                Text('Page ${page + 1} of $pages', style: muted),
              ],
            ),
          ),
          _PageButton(icon: Icons.first_page, tooltip: 'First page', onTap: canBack ? () => onPage(0) : null),
          const SizedBox(width: 6),
          _PageButton(
            icon: Icons.chevron_left,
            label: 'Prev',
            onTap: canBack ? () => onPage(page - 1) : null,
          ),
          const SizedBox(width: 6),
          _PageButton(
            icon: Icons.chevron_right,
            label: 'Next',
            trailingIcon: true,
            onTap: canNext ? () => onPage(page + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({required this.icon, this.label, this.tooltip, this.trailingIcon = false, this.onTap});
  final IconData icon;
  final String? label;
  final String? tooltip;
  final bool trailingIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = enabled ? VG.foreground : VG.mutedForeground.withValues(alpha: 0.5);
    final iconW = Icon(icon, size: 18, color: color);
    final button = Material(
      color: enabled ? VG.card : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: VG.secondary),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: label == null ? 8 : 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!trailingIcon) iconW,
                if (label != null)
                  Text(
                    label!,
                    style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                if (trailingIcon) iconW,
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// A dropdown-style filter, cyan when a value is chosen.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.label, required this.active});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? VG.primary : VG.sidebarForeground;
    return Container(
      height: 34,
      padding: const EdgeInsets.only(left: 12, right: 6),
      decoration: BoxDecoration(
        color: active ? VG.primary.withValues(alpha: 0.12) : VG.card,
        borderRadius: BorderRadius.circular(VG.radius),
        border: Border.all(color: active ? VG.primary.withValues(alpha: 0.4) : VG.secondary),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w500),
          ),
          Icon(Icons.keyboard_arrow_down, size: 18, color: color),
        ],
      ),
    );
  }
}
