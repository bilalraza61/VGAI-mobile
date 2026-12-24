import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/incident_tile.dart';
import '../../widgets/camera_tile.dart' show LiveBadge;
import '../../widgets/mjpeg_view.dart';
import 'live_view.dart';

class LiveCameraScreen extends ConsumerWidget {
  const LiveCameraScreen({super.key, required this.cameraId});
  final String cameraId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(liveProvider).value?.snapshot;
    final cam = snap?.cameras.where((c) => c.id == cameraId).firstOrNull;

    if (cam == null) {
      return Scaffold(
        appBar: AppBar(title: Text(cameraId)),
        body: snap == null
            ? const Center(child: CircularProgressIndicator())
            : const MessageView(icon: Icons.videocam_off_outlined, title: 'Camera not found'),
      );
    }

    final watching = !ref.watch(liveViewOffProvider).contains(cam.id);
    final canStream = cam.isOnline && cam.isHttpStream;
    void toggleView() => ref.read(liveViewOffProvider.notifier).toggle(cam.id);

    final boxes = snap!.boxes.where((b) => b.cameraId == cam.id && b.ageSeconds < 5).toList();
    final recent = snap.recentEvents.events.where((e) => e.cameraId == cam.id).toList();

    return Scaffold(
      appBar: AppBar(title: Text(cam.name)),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: cam.isHttpStream && !watching
                ? _ViewOff(online: cam.isOnline, onWatch: cam.isOnline ? toggleView : null)
                : cam.isHttpStream
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      MjpegView(
                        url: cam.source,
                        overlay: _BoxOverlay(boxes: boxes),
                      ),
                      const Viewfinder(inset: 12, arm: 18),
                      if (cam.isOnline) const Positioned(top: 18, right: 22, child: LiveBadge()),
                    ],
                  )
                : ColoredBox(
                    color: VG.monitor.sidebar,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.videocam_off_outlined, size: 36, color: VG.monitor.mutedForeground),
                            const SizedBox(height: 10),
                            Text(
                              'Live view not available in the app',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: VG.monitor.foreground, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'This camera streams over RTSP or from a video file. '
                              'Open it in the web dashboard to watch it live.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: VG.monitor.mutedForeground, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Panel(
                  children: [
                    _StatusRow(
                      icon: Icons.memory_rounded,
                      label: 'AI detection',
                      value: cam.isOnline ? 'On' : 'Off',
                      color: cam.isOnline ? VG.green : VG.mutedForeground,
                    ),
                    if (cam.isOnline)
                      _StatusRow(icon: Icons.speed_rounded, label: 'Frame rate', value: '${cam.fps} fps'),
                    _StatusRow(
                      icon: Icons.radar_rounded,
                      label: 'Detections right now',
                      value: boxes.isEmpty ? 'None' : '${boxes.length}',
                      color: boxes.isEmpty ? null : VG.red,
                    ),
                  ],
                ),
                if (canStream) ...[
                  const SizedBox(height: 14),
                  watching
                      ? OutlinedButton.icon(
                          onPressed: toggleView,
                          icon: const Icon(Icons.visibility_off_rounded),
                          label: const Text('Turn live view off'),
                        )
                      : FilledButton.icon(
                          onPressed: toggleView,
                          icon: const Icon(Icons.visibility_rounded),
                          label: const Text('Turn live view on'),
                        ),
                  const SizedBox(height: 8),
                  Text(
                    'Only on this phone. The camera keeps running and detecting for everyone.',
                    textAlign: TextAlign.center,
                    style: VGText.small,
                  ),
                ],
                const SizedBox(height: 26),
                const SectionTitle('Recent incidents here'),
                if (recent.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text('Nothing among the latest incidents came from this camera.', style: VGText.meta),
                  )
                else
                  IncidentLog(recent),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.icon, required this.label, required this.value, this.color});
  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Row(
      children: [
        Icon(icon, size: 19, color: VG.mutedForeground),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
        if (color != null) ...[RecDot(color: color!, size: 7), const SizedBox(width: 7)],
        Text(
          value,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color ?? VG.foreground),
        ),
      ],
    ),
  );
}

/// Draws detection boxes. Box coordinates are in the model's 640x640 input space,
/// which is the whole frame resized, so they scale directly to the frame rect.
class _BoxOverlay extends StatelessWidget {
  const _BoxOverlay({required this.boxes});
  final List<LiveBox> boxes;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, size) {
          final sx = size.maxWidth / 640;
          final sy = size.maxHeight / 640;
          return Stack(
            children: [
              for (final b in boxes)
                if (b.bbox.length == 4)
                  Positioned(
                    left: b.bbox[0] * sx,
                    top: b.bbox[1] * sy,
                    width: (b.bbox[2] - b.bbox[0]) * sx,
                    height: (b.bbox[3] - b.bbox[1]) * sy,
                    child: Opacity(
                      opacity: (1 - b.ageSeconds / 5).clamp(0.3, 1.0),
                      child: _Box(box: b),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.box});
  final LiveBox box;

  Color get _color => switch (box.model) {
    'fire' => VG.monitor.amber,
    'fall' => VG.monitor.purple,
    _ => VG.monitor.red,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: _color, width: 2),
        color: _color.withValues(alpha: 0.12),
      ),
      alignment: Alignment.topLeft,
      child: Container(
        color: _color,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        child: Text(
          '${eventLabel(box.model)} ${percent(box.confidence)}',
          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Shown in place of the stream while the live view is off on this phone.
class _ViewOff extends StatelessWidget {
  const _ViewOff({required this.online, this.onWatch});
  final bool online;
  final VoidCallback? onWatch;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: VG.monitor.sidebar,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.visibility_off_outlined, size: 34, color: VG.monitor.mutedForeground),
          const SizedBox(height: 10),
          Text(
            'Live view is off',
            style: TextStyle(color: VG.monitor.foreground, fontWeight: FontWeight.w600),
          ),
          if (onWatch != null) ...[
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: onWatch,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Watch live'),
            ),
          ],
        ],
      ),
    ),
  );
}
