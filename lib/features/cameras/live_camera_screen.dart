import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth_controller.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/incident_tile.dart';
import '../../widgets/mjpeg_view.dart';
import 'cameras_screen.dart';

class LiveCameraScreen extends ConsumerWidget {
  const LiveCameraScreen({super.key, required this.cameraId});
  final String cameraId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(liveProvider).value?.snapshot;
    final cam = snap?.cameras.where((c) => c.id == cameraId).firstOrNull;
    final canControl = ref.watch(authProvider).profile?.canControlCameras ?? false;

    if (cam == null) {
      return Scaffold(
        appBar: AppBar(title: Text(cameraId)),
        body: snap == null
            ? const Center(child: CircularProgressIndicator())
            : const MessageView(icon: Icons.videocam_off_outlined, title: 'Camera not found'),
      );
    }

    final boxes = snap!.boxes.where((b) => b.cameraId == cam.id && b.ageSeconds < 5).toList();
    final recent = snap.recentEvents.events.where((e) => e.cameraId == cam.id).toList();

    return Scaffold(
      appBar: AppBar(title: Text(cam.name)),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: cam.isHttpStream
                ? MjpegView(
                    url: cam.source,
                    overlay: _BoxOverlay(boxes: boxes),
                  )
                : const ColoredBox(
                    color: VG.sidebar,
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.videocam_off_outlined, size: 36, color: VG.mutedForeground),
                            SizedBox(height: 10),
                            Text(
                              'Live view not available in the app',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: VG.foreground, fontWeight: FontWeight.w600),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'This camera streams over RTSP or from a video file. '
                              'Open it in the web dashboard to watch it live.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: VG.mutedForeground, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Pill(
                      cam.isOnline ? 'AI processing on' : 'AI processing off',
                      color: cam.isOnline ? VG.green : VG.mutedForeground,
                    ),
                    const SizedBox(width: 8),
                    if (boxes.isNotEmpty)
                      Pill(
                        '${boxes.length} live detection${boxes.length == 1 ? '' : 's'}',
                        color: severityColor('critical'),
                        icon: Icons.radar,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (canControl)
                  FilledButton.tonalIcon(
                    onPressed: () => toggleCamera(context, ref, cam),
                    icon: Icon(cam.isOnline ? Icons.stop_circle_outlined : Icons.play_circle_outline),
                    label: Text(cam.isOnline ? 'Stop processing' : 'Start processing'),
                  ),
                const SizedBox(height: 20),
                Text(
                  'Recent incidents on this camera',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (recent.isEmpty)
                  Text('None among the latest incidents.', style: Theme.of(context).textTheme.bodySmall)
                else
                  for (final e in recent) ...[IncidentTile(e), const SizedBox(height: 8)],
              ],
            ),
          ),
        ],
      ),
    );
  }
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
    'fire' => VG.amber,
    'fall' => VG.purple,
    _ => VG.red,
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
