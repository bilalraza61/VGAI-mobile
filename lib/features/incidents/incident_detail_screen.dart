import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';

const resolutionOptions = ['False Alarm', 'Resolved by Guard', 'System Test', 'Other'];

class IncidentDetailScreen extends ConsumerStatefulWidget {
  const IncidentDetailScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<IncidentDetailScreen> createState() => _IncidentDetailScreenState();
}

class _IncidentDetailScreenState extends ConsumerState<IncidentDetailScreen> {
  bool _busy = false;

  void _refreshAll() {
    ref.invalidate(incidentProvider(widget.id));
    ref.invalidate(evidenceProvider(widget.id));
    ref.invalidate(notesProvider(widget.id));
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      _refreshAll();
      if (mounted) showSnack(context, success);
    } catch (e) {
      if (mounted) showSnack(context, describeError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _acknowledge() {
    final api = ref.read(apiProvider);
    final name = ref.read(authProvider).displayName;
    return _run(() => api.acknowledge(widget.id, name), 'Incident acknowledged');
  }

  Future<void> _resolve() async {
    final result = await showModalBottomSheet<(String, String)>(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ResolveSheet(),
    );
    if (result == null) return;
    final api = ref.read(apiProvider);
    final name = ref.read(authProvider).displayName;
    await _run(
      () => api.resolve(widget.id, userName: name, resolution: result.$1, note: result.$2),
      'Incident resolved',
    );
  }

  Future<void> _addNote(String text) {
    final api = ref.read(apiProvider);
    final name = ref.read(authProvider).displayName;
    return _run(() => api.addNote(widget.id, text, name), 'Note added');
  }

  @override
  Widget build(BuildContext context) {
    final incident = ref.watch(incidentProvider(widget.id));
    final profile = ref.watch(authProvider).profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Incident'),
        actions: [IconButton(onPressed: _refreshAll, icon: const Icon(Icons.refresh))],
      ),
      body: incident.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView(
          icon: Icons.error_outline,
          title: 'Could not load this incident',
          message: describeError(e),
          onRetry: _refreshAll,
        ),
        data: (inc) => RefreshIndicator(
          onRefresh: () async => _refreshAll(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _Header(inc),
              const SizedBox(height: 14),
              // Footage first, then the response buttons, then the facts:
              // the order a responder needs them in.
              _EvidenceSection(incidentId: inc.id, fallback: inc),
              const SizedBox(height: 14),
              if (profile?.canHandleIncidents ?? false)
                _Actions(incident: inc, busy: _busy, onAcknowledge: _acknowledge, onResolve: _resolve)
              else
                const Text(
                  'Your role (viewer) can see incidents but not act on them.',
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 14),
              _DetailsCard(inc),
              const SizedBox(height: 20),
              _NotesSection(
                incidentId: inc.id,
                // The backend accepts follow-up notes only once an incident is resolved.
                canWrite: (profile?.canHandleIncidents ?? false) && inc.isResolved,
                busy: _busy,
                onAdd: _addNote,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.inc);
  final Incident inc;

  @override
  Widget build(BuildContext context) {
    final color = severityColor(inc.severity);
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(child: EventIcon(inc.eventType, color: color, size: 28)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${eventLabel(inc.eventType)} detected',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, children: [SeverityPill(inc.severity), StatusPill(inc.status)]),
            ],
          ),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- evidence --

class _EvidenceSection extends ConsumerWidget {
  const _EvidenceSection({required this.incidentId, required this.fallback});
  final String incidentId;
  final Incident fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(apiProvider);
    final evidence = ref.watch(evidenceProvider(incidentId)).value;
    final snapshot = api.resolveUrl(evidence?.snapshotUrl ?? fallback.snapshotUrl);
    final clip = api.resolveUrl(evidence?.clipUrl ?? fallback.clipUrl);
    final clipStatus = evidence?.clipStatus;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: snapshot == null
                ? const _MediaPlaceholder(icon: Icons.image_not_supported_outlined, text: 'No snapshot')
                : GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => _FullImage(url: snapshot, headers: api.mediaHeaders(snapshot)),
                        fullscreenDialog: true,
                      ),
                    ),
                    child: CachedNetworkImage(
                      imageUrl: snapshot,
                      httpHeaders: api.mediaHeaders(snapshot),
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const Center(child: CircularProgressIndicator()),
                      errorWidget: (_, _, _) => const _MediaPlaceholder(
                        icon: Icons.broken_image_outlined,
                        text: 'Snapshot not available yet',
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        if (clip != null)
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _ClipPlayer(url: clip, headers: api.mediaHeaders(clip)),
                fullscreenDialog: true,
              ),
            ),
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Play video clip'),
          )
        else
          Text(
            switch (clipStatus) {
              'failed' => 'Video clip failed: ${evidence?.clipError ?? 'unknown error'}',
              _ => 'Video clip is still being recorded or uploaded.',
            },
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}

class _MediaPlaceholder extends StatelessWidget {
  const _MediaPlaceholder({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 6),
          Text(text, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

class _FullImage extends StatelessWidget {
  const _FullImage({required this.url, this.headers = const {}});
  final String url;
  final Map<String, String> headers;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
    body: InteractiveViewer(
      maxScale: 5,
      child: Center(
        child: CachedNetworkImage(imageUrl: url, httpHeaders: headers, fit: BoxFit.contain),
      ),
    ),
  );
}

class _ClipPlayer extends StatefulWidget {
  const _ClipPlayer({required this.url, this.headers = const {}});
  final String url;
  final Map<String, String> headers;
  @override
  State<_ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<_ClipPlayer> {
  late final VideoPlayerController _c;
  String? _error;

  @override
  void initState() {
    super.initState();
    _c = VideoPlayerController.networkUrl(Uri.parse(widget.url), httpHeaders: widget.headers);
    _c
        .initialize()
        .then((_) {
          if (!mounted) return;
          setState(() {});
          _c
            ..setLooping(true)
            ..play();
        })
        .catchError((Object e) {
          if (mounted) setState(() => _error = '$e');
        });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('Clip')),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not play the clip.\n$_error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
              )
            : !_c.value.isInitialized
            ? const CircularProgressIndicator()
            : GestureDetector(
                onTap: () => setState(() => _c.value.isPlaying ? _c.pause() : _c.play()),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AspectRatio(aspectRatio: _c.value.aspectRatio, child: VideoPlayer(_c)),
                    VideoProgressIndicator(_c, allowScrubbing: true),
                  ],
                ),
              ),
      ),
    );
  }
}

// --------------------------------------------------------------- details --

class _DetailsCard extends StatelessWidget {
  const _DetailsCard(this.inc);
  final Incident inc;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      ('Camera', inc.cameraId),
      ('Detected', '${timeAgo(inc.startTime)}\n${fullTime(inc.startTime)}'),
      ('Confidence', percent(inc.confidence)),
      if (inc.modelVersion != null) ('Model', inc.modelVersion!),
      if (inc.acknowledgedBy != null)
        (
          'Acknowledged',
          '${inc.acknowledgedBy}'
              '${inc.acknowledgedTime == null ? '' : '\n${fullTime(inc.acknowledgedTime!)}'}',
        ),
      if (inc.resolvedBy != null)
        (
          'Resolved',
          '${inc.resolvedBy}'
              '${inc.resolvedTime == null ? '' : '\n${fullTime(inc.resolvedTime!)}'}',
        ),
      if (inc.resolution != null) ('Resolution', inc.resolution!),
      ('Incident ID', inc.id),
    ];
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(label, style: TextStyle(color: muted)),
                    ),
                    Expanded(child: SelectableText(value)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.incident,
    required this.busy,
    required this.onAcknowledge,
    required this.onResolve,
  });
  final Incident incident;
  final bool busy;
  final VoidCallback onAcknowledge;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    if (incident.isResolved) {
      return const Center(child: Pill('This incident is closed', color: VG.green));
    }
    return Row(
      children: [
        if (incident.isActive) ...[
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: busy ? null : onAcknowledge,
              icon: const Icon(Icons.visibility),
              label: const Text('Acknowledge', maxLines: 1, softWrap: false, overflow: TextOverflow.fade),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: FilledButton.icon(
            onPressed: busy ? null : onResolve,
            icon: const Icon(Icons.task_alt),
            label: const Text('Resolve'),
          ),
        ),
      ],
    );
  }
}

class _ResolveSheet extends StatefulWidget {
  const _ResolveSheet();
  @override
  State<_ResolveSheet> createState() => _ResolveSheetState();
}

class _ResolveSheetState extends State<_ResolveSheet> {
  String _resolution = resolutionOptions.first;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Resolve incident',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          RadioGroup<String>(
            groupValue: _resolution,
            onChanged: (v) => setState(() => _resolution = v ?? _resolution),
            child: Column(
              children: [
                for (final r in resolutionOptions)
                  RadioListTile<String>(value: r, title: Text(r), contentPadding: EdgeInsets.zero),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context, (_resolution, _note.text)),
            child: const Text('Resolve'),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- notes --

class _NotesSection extends ConsumerStatefulWidget {
  const _NotesSection({
    required this.incidentId,
    required this.canWrite,
    required this.busy,
    required this.onAdd,
  });
  final String incidentId;
  final bool canWrite;
  final bool busy;
  final Future<void> Function(String) onAdd;

  @override
  ConsumerState<_NotesSection> createState() => _NotesSectionState();
}

class _NotesSectionState extends ConsumerState<_NotesSection> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    await widget.onAdd(t);
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(notesProvider(widget.incidentId));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Activity & notes', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (widget.canWrite)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(hintText: 'Add a follow-up note…', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: widget.busy ? null : _submit, icon: const Icon(Icons.send)),
            ],
          ),
        const SizedBox(height: 10),
        notes.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text('Could not load notes: ${describeError(e)}'),
          data: (list) => list.isEmpty
              ? Text('No notes yet.', style: theme.textTheme.bodySmall)
              : Column(
                  children: [
                    for (final n in list)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 16,
                          child: Icon(n.isSystem ? Icons.settings_suggest : Icons.person, size: 16),
                        ),
                        title: Text(n.content),
                        subtitle: Text('${n.displayName} · ${timeAgo(n.time)}'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
