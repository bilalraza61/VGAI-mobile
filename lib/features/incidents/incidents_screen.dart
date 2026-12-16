import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/incident_tile.dart';

class IncidentsScreen extends ConsumerStatefulWidget {
  const IncidentsScreen({super.key, this.initialStatus});
  final String? initialStatus;

  @override
  ConsumerState<IncidentsScreen> createState() => _IncidentsScreenState();
}

class _IncidentsScreenState extends ConsumerState<IncidentsScreen> {
  static const _pageSize = 30;

  String? _status;
  String? _severity;
  String? _type;
  String? _period;

  final _items = <Incident>[];
  int _total = 0;
  bool _loading = false;
  String? _error;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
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

  Future<void> _reload() async {
    _items.clear();
    _total = 0;
    await _fetch();
  }

  Future<void> _loadMore() async {
    if (_loading || _items.length >= _total) return;
    await _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(apiProvider)
          .listIncidents(
            limit: _pageSize,
            offset: _items.length,
            status: _status,
            severity: _severity,
            eventType: _type,
            timePeriod: _period,
          );
      if (!mounted) return;
      setState(() {
        _items.addAll(page.events);
        _total = page.total;
      });
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Refresh the first page when the backend reports new incidents.
    ref.listen(liveProvider, (prev, next) {
      final before = prev?.value?.snapshot?.recentEvents.total;
      final after = next.value?.snapshot?.recentEvents.total;
      if (before != null && after != null && after > before && !_loading) _reload();
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Incidents')),
      body: Column(
        children: [
          _filters(),
          Expanded(child: _list()),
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
    if (_items.isEmpty && _error != null) {
      return MessageView(
        icon: Icons.cloud_off,
        title: 'Could not load incidents',
        message: _error,
        onRetry: _reload,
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _items.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          if (i < _items.length) return IncidentTile(_items[i]);
          if (_loading) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Showing ${_items.length} of $_total',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );
        },
      ),
    );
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
