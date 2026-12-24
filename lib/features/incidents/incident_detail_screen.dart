import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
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

    final canAct = profile?.canHandleIncidents ?? false;
    final loaded = incident.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Incident'),
        actions: [
          IconButton(tooltip: 'Refresh', onPressed: _refreshAll, icon: const Icon(Icons.refresh_rounded)),
          const SizedBox(width: 8),
        ],
      ),
      // Response buttons stay under the thumb while the facts scroll.
      bottomNavigationBar: loaded == null || loaded.isResolved || !canAct
          ? null
          : _Actions(incident: loaded, busy: _busy, onAcknowledge: _acknowledge, onResolve: _resolve),
      body: incident.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => MessageView(
          icon: Icons.error_outline,
          title: "Couldn't load this incident",
          message: describeError(e),
          onRetry: _refreshAll,
        ),
        data: (inc) => RefreshIndicator(
          onRefresh: () async => _refreshAll(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              // Footage first, then what it is, then the timeline: the order
              // a responder needs them in.
              _EvidenceSection(incidentId: inc.id, fallback: inc),
              const SizedBox(height: 18),
              _Header(inc),
              if (!canAct) ...[
                const SizedBox(height: 14),
                const _Note(icon: Icons.visibility_outlined, text: 'Viewers can see incidents but not act on them.'),
              ],
              if (inc.isResolved) ...[
                const SizedBox(height: 14),
                _Note(
                  icon: Icons.task_alt_rounded,
                  tint: VG.green,
                  text: inc.resolution == null ? 'This incident is closed.' : 'Closed as ${inc.resolution}.',
                ),
              ],
              const SizedBox(height: 22),
              const SectionTitle('Timeline'),
              _Timeline(inc),
              const SizedBox(height: 22),
              const SectionTitle('Details'),
              _DetailsCard(inc),
              const SizedBox(height: 22),
              _NotesSection(
                incidentId: inc.id,
                // The backend accepts follow-up notes only once an incident is resolved.
                canWrite: canAct && inc.isResolved,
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

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, this.tint});
  final IconData icon;
  final String text;

  /// Neutral (muted) when null.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final color = tint ?? VG.mutedForeground;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(VG.radius)),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: tint == null ? VG.sidebarForeground : color)),
          ),
        ],
      ),
    );
  }
}

/// What happened to the incident, in order. A real sequence, so it is drawn
/// as one: done steps are filled, the next step is hollow.
class _Timeline extends StatelessWidget {
  const _Timeline(this.inc);
  final Incident inc;

  @override
  Widget build(BuildContext context) {
    final steps = <(String, String?, DateTime?, bool, Color)>[
      (
        'Detected by ${inc.cameraId}',
        '${percent(inc.confidence)} confidence',
        inc.startTime,
        true,
        severityColor(inc.severity),
      ),
      (
        'Acknowledged',
        inc.acknowledgedBy,
        inc.acknowledgedTime,
        inc.acknowledgedBy != null || inc.status != 'active',
        VG.amber,
      ),
      ('Resolved', inc.resolvedBy, inc.resolvedTime, inc.isResolved, VG.green),
    ];
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      dividerIndent: 0,
      children: [
        Column(
          children: [
            for (final (i, (title, who, at, done, color)) in steps.indexed)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 22,
                      child: Column(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            margin: const EdgeInsets.only(top: 3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: done ? color : Colors.transparent,
                              border: Border.all(color: done ? color : VG.accent, width: 2),
                            ),
                          ),
                          if (i < steps.length - 1)
                            Expanded(
                              child: Container(width: 2, color: done ? color.withValues(alpha: 0.45) : VG.secondary),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: VGText.rowTitle.copyWith(color: done ? VG.foreground : VG.mutedForeground),
                            ),
                            if (done && (who != null || at != null)) ...[
                              const SizedBox(height: 3),
                              Text([?who, if (at != null) fullTime(at)].join(', '), style: VGText.meta),
                            ] else if (!done) ...[
                              const SizedBox(height: 3),
                              Text('Waiting', style: VGText.meta),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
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
          width: 54,
          height: 54,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
          child: Center(child: EventIcon(inc.eventType, color: color, size: 26)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${eventLabel(inc.eventType)} detected', style: VGText.title),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SeverityPill(inc.severity),
                  StatusPill(inc.status),
                  Text(timeAgo(inc.startTime), style: VGText.small),
                ],
              ),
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
          borderRadius: BorderRadius.circular(VG.radiusFrame + 4),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                snapshot == null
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
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0, 0.3, 0.7, 1],
                        colors: [Color(0x80000000), Colors.transparent, Colors.transparent, Color(0x80000000)],
                      ),
                    ),
                  ),
                ),
                const Viewfinder(),
                Positioned(
                  top: 14,
                  left: 16,
                  child: Row(
                    children: [
                      const RecDot(size: 7),
                      const SizedBox(width: 6),
                      Text(fallback.cameraId, style: VGText.osd.copyWith(fontSize: 13)),
                    ],
                  ),
                ),
                Positioned(bottom: 14, left: 16, child: Text(fullTime(fallback.startTime), style: VGText.osd)),
                if (snapshot != null)
                  const Positioned(
                    bottom: 10,
                    right: 12,
                    child: IgnorePointer(child: Icon(Icons.zoom_out_map_rounded, color: Colors.white70, size: 18)),
                  ),
              ],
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
            label: const Text('Play the recorded clip'),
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

/// The photo and clip viewers are black in both looks, so the status and
/// navigation bar icons stay light there.
const _onBlackBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

class _FullImage extends StatelessWidget {
  const _FullImage({required this.url, this.headers = const {}});
  final String url;
  final Map<String, String> headers;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: _onBlackBars,
    child: Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: InteractiveViewer(
        maxScale: 5,
        child: Center(
          child: CachedNetworkImage(imageUrl: url, httpHeaders: headers, fit: BoxFit.contain),
        ),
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _onBlackBars,
      child: Scaffold(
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
      ('Detected at', fullTime(inc.startTime)),
      ('Confidence', percent(inc.confidence)),
      if (inc.modelVersion != null) ('Model', inc.modelVersion!),
      if (inc.resolution != null) ('Resolution', inc.resolution!),
      ('Incident ID', inc.id),
    ];
    return Panel(
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 112, child: Text(label, style: VGText.meta.copyWith(fontSize: 14))),
                Expanded(
                  child: SelectableText(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14.5)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.incident, required this.busy, required this.onAcknowledge, required this.onResolve});
  final Incident incident;
  final bool busy;
  final VoidCallback onAcknowledge;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: VG.sidebar,
        border: Border(top: BorderSide(color: VG.barBorder, width: 1.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              if (incident.isActive) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : onAcknowledge,
                    icon: const Icon(Icons.visibility_outlined, size: 20),
                    label: const Text('Acknowledge', maxLines: 1, softWrap: false, overflow: TextOverflow.fade),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton.icon(
                  onPressed: busy ? null : onResolve,
                  style: FilledButton.styleFrom(backgroundColor: VG.green, foregroundColor: VG.background),
                  icon: const Icon(Icons.task_alt_rounded, size: 20),
                  label: const Text('Resolve'),
                ),
              ),
            ],
          ),
        ),
      ),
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
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + sheetBottomInset(context)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Resolve incident', style: VGText.title),
          const SizedBox(height: 4),
          Text('What was it?', style: VGText.meta),
          const SizedBox(height: 8),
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
            style: FilledButton.styleFrom(backgroundColor: VG.green, foregroundColor: VG.background),
            child: const Text('Resolve incident'),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- notes --

class _NotesSection extends ConsumerStatefulWidget {
  const _NotesSection({required this.incidentId, required this.canWrite, required this.busy, required this.onAdd});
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Notes'),
        if (widget.canWrite)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(hintText: 'Add a follow-up note'),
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
              ? Text('No notes yet. Notes can be added once the incident is resolved.', style: VGText.meta)
              : Column(
                  children: [
                    for (final n in list)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 17,
                          backgroundColor: VG.muted,
                          foregroundColor: VG.sidebarForeground,
                          child: Icon(n.isSystem ? Icons.settings_suggest_outlined : Icons.person_outline, size: 17),
                        ),
                        title: Text(n.content),
                        subtitle: Text('${n.displayName}, ${timeAgo(n.time)}'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
