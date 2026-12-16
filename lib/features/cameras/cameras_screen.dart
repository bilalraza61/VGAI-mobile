import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../models/models.dart';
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
      appBar: AppBar(title: const Text('Cameras')),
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
            for (final cam in cams) ...[
              _CameraCard(cam: cam, canControl: canControl),
              const SizedBox(height: 10),
            ],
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
    final theme = Theme.of(context);
    final online = cam.isOnline;
    final color = online ? VG.green : VG.mutedForeground;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/camera/${Uri.encodeComponent(cam.id)}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(online ? Icons.videocam : Icons.videocam_off, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cam.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Pill(online ? 'Online' : 'Offline', color: color),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${cam.id} · ${cam.fps} fps',
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (canControl)
                Switch(value: online, onChanged: (_) => toggleCamera(context, ref, cam))
              else
                const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
