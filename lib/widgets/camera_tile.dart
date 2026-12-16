import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../models/models.dart';
import 'mjpeg_view.dart';

/// A 16:9 camera tile in the style of surveillance apps: the picture fills the
/// tile, with a LIVE / OFFLINE badge on top and the camera name over a fade.
class CameraTile extends StatelessWidget {
  const CameraTile({super.key, required this.cam, this.onTap, this.action, this.dense = false});
  final CameraInfo cam;
  final VoidCallback? onTap;

  /// Optional control in the top-right corner, e.g. start/stop.
  final Widget? action;

  /// Smaller type for the home screen's horizontal strip.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final online = cam.isOnline;
    final livePreview = online && cam.isHttpStream;

    return ClipRRect(
      borderRadius: BorderRadius.circular(VG.radius),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (livePreview) MjpegView(url: cam.source, compact: true) else _Placeholder(online: online, dense: dense),
            // Fade so the name stays readable over any footage.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.45, 1],
                  colors: [Colors.transparent, Color(0xCC000000)],
                ),
              ),
            ),
            Positioned(top: 10, left: 10, child: _StateBadge(online: online)),
            if (action != null) Positioned(top: 4, right: 4, child: action!),
            Positioned(
              left: 12,
              right: 12,
              bottom: dense ? 9 : 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    cam.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white, fontSize: dense ? 13.5 : 16, fontWeight: FontWeight.w700),
                  ),
                  if (!dense) ...[
                    const SizedBox(height: 2),
                    Text(
                      online ? '${cam.fps} fps · AI detection on' : 'Not streaming',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.online, required this.dense});
  final bool online;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [VG.muted, VG.card]),
      ),
      child: Center(
        child: Padding(
          padding: EdgeInsets.only(bottom: dense ? 18 : 26),
          child: Icon(
            online ? Icons.videocam_outlined : Icons.videocam_off_outlined,
            color: VG.mutedForeground.withValues(alpha: 0.5),
            size: dense ? 26 : 34,
          ),
        ),
      ),
    );
  }
}

class _StateBadge extends StatelessWidget {
  const _StateBadge({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: online ? VG.red : Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        online ? 'LIVE' : 'OFFLINE',
        style: TextStyle(
          color: online ? Colors.white : Colors.white70,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
