import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/connection_banner.dart';
import '../../widgets/incident_tile.dart';
import '../notifications/notifications_screen.dart' show acknowledgedCountProvider;

class IncidentsScreen extends ConsumerStatefulWidget {
  const IncidentsScreen({super.key, this.initialStatus});

  /// Status to open with, from the link (`/incidents?status=...`). Without one
  /// the screen opens on active incidents, the ones that need someone now;
  /// `all` shows every status.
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
    _status = statusFromLink(widget.initialStatus);
    _reload();
  }

  @override
  void didUpdateWidget(IncidentsScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialStatus != old.initialStatus) {
      _status = statusFromLink(widget.initialStatus);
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
      appBar: AppBar(
        title: const Text('Incidents'),
        actions: [
          IconButton(
            tooltip: 'Filter by severity, type and period',
            onPressed: _openFilters,
            icon: Badge(
              isLabelVisible: _filterCount > 0,
              backgroundColor: VG.primary,
              textColor: VG.background,
              label: Text('$_filterCount'),
              child: Icon(_filterCount > 0 ? Icons.filter_alt_rounded : Icons.filter_alt_outlined),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _appliedFilters(),
          if (_loading && _items.isNotEmpty) const LinearProgressIndicator(minHeight: 2),
          if (_items.isNotEmpty && isOffline(ref))
            const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 0), child: ConnectionBanner()),
          Expanded(child: _list()),
          if (_total > 0) _Pager(page: _page, pageSize: pageSize, total: _total, busy: _loading, onPage: _goTo),
        ],
      ),
    );
  }

  /// How many of severity, type and period are set.
  /// Filters set in the panel: severity, type, period, and "all statuses".
  int get _filterCount => [_severity, _type, _period].where((v) => v != null).length + (_status == null ? 1 : 0);

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<IncidentFilters>(
      context: context,
      // Above the bottom navigation bar, not inside the tab.
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _IncidentFilterSheet(initial: (status: _status, severity: _severity, type: _type, period: _period)),
    );
    if (result == null) return;
    setState(() {
      _status = result.status;
      _severity = result.severity;
      _type = result.type;
      _period = result.period;
    });
    _reload();
  }

  /// Status chips (active by default), then any filters set in the panel as
  /// tags with a cross to remove them.
  Widget _appliedFilters() {
    // A dot on Acknowledged while any acknowledged alert is still waiting to
    // be resolved, so nobody forgets to come back to them.
    final acknowledgedWaiting = (ref.watch(acknowledgedCountProvider).value ?? 0) > 0;
    Widget status(String key) {
      final dot = key == 'acknowledged' && acknowledgedWaiting;
      return ChoiceChip(
        // The dot sits on the top-right corner of the word, inside the chip.
        // The dot floats above the word, just before the final "d", clear of the letters.
        label: Stack(
          clipBehavior: Clip.none,
          children: [
            Text(_statuses[key]!),
            if (dot)
              Positioned(
                top: -4,
                right: 5.5,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(color: VG.amber, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
        selected: _status == key,
        onSelected: (_) {
          setState(() => _status = key);
          _reload();
        },
      );
    }

    final tags = <(String, VoidCallback)>[
      if (_status == null) ('All statuses', () => _status = 'active'),
      if (_severity != null) (_severities[_severity]!, () => _severity = null),
      if (_type != null) (_types[_type]!, () => _type = null),
      if (_period != null) (_periods[_period]!, () => _period = null),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Centred; wraps onto a second line on narrow phones rather than clipping.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [for (final k in _statuses.keys) status(k)],
          ),
        ),
        if (tags.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                for (final (label, remove) in tags)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InputChip(
                      label: Text(label),
                      onPressed: _openFilters,
                      deleteIcon: const Icon(Icons.close_rounded, size: 16),
                      onDeleted: () {
                        setState(remove);
                        _reload();
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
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
        title: "Couldn't load incidents",
        message: _error,
        onRetry: () => _goTo(_page),
      );
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          children: [
            const SizedBox(height: 80),
            if (_status == 'active' && _severity == null && _type == null && _period == null)
              const MessageView(
                icon: Icons.verified_user_outlined,
                title: 'No active incidents',
                message: 'Everything has been acknowledged or resolved.',
              )
            else
              const MessageView(
                icon: Icons.filter_alt_off_outlined,
                title: 'No incidents match',
                message: 'Try a different status, type or time period.',
              ),
            Center(
              child: TextButton(
                onPressed: () {
                  setState(() => _status = _severity = _type = _period = null);
                  _reload();
                },
                child: const Text('Show all incidents'),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => IncidentCard(_items[i]),
      ),
    );
  }
}

/// Status shown when Incidents opens from a link: [link] if it names one,
/// none (every status) for `all`, otherwise active.
String? statusFromLink(String? link) => switch (link) {
  'all' => null,
  null || '' => 'active',
  _ => link,
};

/// The four filters together.
typedef IncidentFilters = ({String? status, String? severity, String? type, String? period});

const _statuses = {'active': 'Active', 'acknowledged': 'Acknowledged', 'resolved': 'Resolved'};
const _severities = {'critical': 'Critical', 'high': 'High', 'medium': 'Medium', 'low': 'Low'};
const _types = {'weapon': 'Weapon', 'fire': 'Fire', 'fall': 'Fall'};
const _periods = {'24h': 'Last 24 hours', '7days': 'Last 7 days', '30days': 'Last 30 days'};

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
        color: VG.sidebar,
        border: Border(top: BorderSide(color: VG.card, width: 1.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Showing ${pageRangeLabel(page, pageSize, total)}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
                Text('Page ${page + 1} of $pages', style: muted),
              ],
            ),
          ),
          _PageButton(icon: Icons.first_page, tooltip: 'First page', onTap: canBack ? () => onPage(0) : null),
          const SizedBox(width: 6),
          _PageButton(icon: Icons.chevron_left, label: 'Prev', onTap: canBack ? () => onPage(page - 1) : null),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: label == null ? 10 : 12),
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

/// Severity, type and period in one panel, opened from the filter button.
class _IncidentFilterSheet extends StatefulWidget {
  const _IncidentFilterSheet({required this.initial});
  final IncidentFilters initial;
  @override
  State<_IncidentFilterSheet> createState() => _IncidentFilterSheetState();
}

class _IncidentFilterSheetState extends State<_IncidentFilterSheet> {
  late String? _status = widget.initial.status;
  late String? _severity = widget.initial.severity;
  late String? _type = widget.initial.type;
  late String? _period = widget.initial.period;

  Widget _group(
    String title,
    String anyLabel,
    Map<String, String> options,
    String? value,
    void Function(String?) set, {
    Widget? Function(String key, bool selected)? icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: VGText.rowTitle),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(label: Text(anyLabel), selected: value == null, onSelected: (_) => setState(() => set(null))),
            for (final e in options.entries)
              ChoiceChip(
                avatar: icon?.call(e.key, value == e.key),
                label: Text(e.value),
                selected: value == e.key,
                onSelected: (_) => setState(() => set(e.key)),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + sheetBottomInset(context)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Filter incidents', style: VGText.title),
            const SizedBox(height: 20),
            Material(
              color: VG.muted,
              borderRadius: BorderRadius.circular(VG.radius),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                title: const Text('Show all statuses'),
                subtitle: const Text('Active, acknowledged and resolved together'),
                value: _status == null,
                onChanged: (v) => setState(() => _status = v ? null : 'active'),
              ),
            ),
            const SizedBox(height: 20),
            _group(
              'Severity',
              'Any severity',
              _severities,
              _severity,
              (v) => _severity = v,
              icon: (k, selected) => Icon(Icons.circle, size: 10, color: severityColor(k)),
            ),
            const SizedBox(height: 20),
            _group(
              'Alert type',
              'Any type',
              _types,
              _type,
              (v) => _type = v,
              icon: (k, selected) => EventIcon(k, size: 16, color: selected ? Colors.white : VG.mutedForeground),
            ),
            const SizedBox(height: 20),
            _group('Period', 'Any time', _periods, _period, (v) => _period = v),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop<IncidentFilters>(context, (
                      status: 'active',
                      severity: null,
                      type: null,
                      period: null,
                    )),
                    child: const Text('Clear'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop<IncidentFilters>(context, (
                      status: _status,
                      severity: _severity,
                      type: _type,
                      period: _period,
                    )),
                    child: const Text('Show incidents'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
