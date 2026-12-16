import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
import '../../widgets/camera_tile.dart';
import '../../widgets/connection_banner.dart';

/// Start or stop a camera's processing, reporting the result in a snackbar.
Future<void> toggleCamera(BuildContext context, WidgetRef ref, CameraInfo cam) async {
  final api = ref.read(apiProvider);
  try {
    if (cam.isOnline) {
      await api.stopCamera(cam.id);
    } else {
      await api.startCamera(cam.id);
    }
    if (context.mounted) {
      showSnack(context, cam.isOnline ? 'Stopping ${cam.name}…' : 'Starting ${cam.name}…');
    }
  } catch (e) {
    if (context.mounted) showSnack(context, describeError(e), error: true);
  }
}

class CamerasScreen extends ConsumerWidget {
  const CamerasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final cams = live.value?.snapshot?.cameras;
    final canControl = ref.watch(authProvider).profile?.canControlCameras ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cameras'),
        actions: [
          if (cams != null && cams.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${cams.where((c) => c.isOnline).length} of ${cams.length} live',
                  style: const TextStyle(color: VG.mutedForeground, fontSize: 13),
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
                message: 'Add cameras from the web dashboard.',
              ),
            )
          else
            for (final cam in cams) ...[_CameraCard(cam: cam, canControl: canControl), const SizedBox(height: 14)],
        ],
      ),
    );
  }
}

class _CameraCard extends ConsumerWidget {
  const _CameraCard({required this.cam, required this.canControl});
  final CameraInfo cam;
  final bool canControl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CameraTile(
      cam: cam,
      onTap: () => context.push('/camera/${Uri.encodeComponent(cam.id)}'),
      action: canControl
          ? IconButton(
              tooltip: cam.isOnline ? 'Stop camera' : 'Start camera',
              onPressed: () => toggleCamera(context, ref, cam),
              style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.55)),
              icon: Icon(cam.isOnline ? Icons.stop_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 20),
            )
          : null,
    );
  }
}
