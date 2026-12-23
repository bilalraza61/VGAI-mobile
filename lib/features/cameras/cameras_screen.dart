import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/camera_tile.dart';
import '../../widgets/connection_banner.dart';
import 'live_view.dart';

class CamerasScreen extends ConsumerWidget {
  const CamerasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final raw = live.value?.snapshot?.cameras;
    final cams = raw == null ? null : liveFirst(raw);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cameras'),
        actions: [
          if (cams != null && cams.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Center(
                child: Pill(
                  '${cams.where((c) => c.isOnline).length} of ${cams.length} live',
                  color: VG.green,
                  icon: Icons.circle,
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (cams != null) const ConnectionBanner(),
          if (cams == null && live.value?.error == null)
            const Padding(
              padding: EdgeInsets.only(top: 120),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (cams == null)
            const OfflineView(compact: true)
          else if (cams.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 80),
              child: MessageView(
                icon: Icons.videocam_off_outlined,
                title: 'No cameras registered',
                message: 'Cameras are added from the web dashboard.',
              ),
            )
          else
            for (final cam in cams) ...[_CameraCard(cam: cam), const SizedBox(height: 14)],
        ],
      ),
    );
  }
}

class _CameraCard extends ConsumerWidget {
  const _CameraCard({required this.cam});
  final CameraInfo cam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final watching = !ref.watch(liveViewOffProvider).contains(cam.id);
    final canStream = cam.isOnline && cam.isHttpStream;
    return CameraTile(
      cam: cam,
      watching: watching,
      onTap: () => context.push('/camera/${Uri.encodeComponent(cam.id)}'),
      // Turns the picture on or off on this phone only; the camera keeps running.
      action: canStream
          ? IconButton(
              tooltip: watching ? 'Turn live view off' : 'Turn live view on',
              onPressed: () => ref.read(liveViewOffProvider.notifier).toggle(cam.id),
              style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.5)),
              icon: Icon(
                watching ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                color: Colors.white,
                size: 20,
              ),
            )
          : null,
    );
  }
}
