import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ui.dart';
import '../models/models.dart';
import 'mjpeg_view.dart';

/// A 16:9 camera frame dressed like a CCTV monitor: viewfinder corners, the
/// camera name and a recording lamp burnt in at the top, and the time ticking
/// in the corner while it streams.
class CameraTile extends StatelessWidget {
  const CameraTile({super.key, required this.cam, this.onTap, this.action, this.dense = false, this.watching = true});
  final CameraInfo cam;
  final VoidCallback? onTap;

  /// Optional control in the bottom-right corner, e.g. live view on/off.
  final Widget? action;

  /// False when the live picture is turned off on this phone.
  final bool watching;

  /// Smaller type for the home screen's horizontal strip.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final online = cam.isOnline;
    final livePreview = online && cam.isHttpStream && watching;
    final pad = dense ? 10.0 : 14.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(VG.radiusFrame),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (livePreview)
              MjpegView(url: cam.source, compact: true)
            else
              _Placeholder(
                online: online,
                dense: dense,
                viewOff: online && cam.isHttpStream && !watching,
                notInApp: online && !cam.isHttpStream,
              ),
            // Shade top and bottom so the burnt-in text reads over any footage.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.32, 0.62, 1],
                  colors: [Color(0x99000000), Colors.transparent, Colors.transparent, Color(0x99000000)],
                ),
              ),
            ),
            Viewfinder(
              color: online ? const Color(0xB3FFFFFF) : const Color(0x4DFFFFFF),
              inset: dense ? 6 : 9,
              arm: dense ? 9 : 14,
            ),
            Positioned(
              top: pad,
              left: pad + 2,
              right: pad + 2,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      cam.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VGText.osd.copyWith(fontSize: dense ? 12.5 : 15),
                    ),
                  ),
                  // LIVE sits in the top-right corner, like a broadcast tag.
                  if (online) ...[SizedBox(width: dense ? 6 : 8), LiveBadge(dense: dense)],
                ],
              ),
            ),
            Positioned(
              left: pad + 2,
              bottom: pad,
              child: online
                  ? _OsdClock(style: VGText.osd.copyWith(fontSize: dense ? 11 : 12.5))
                  : Text(
                      'Offline',
                      style: VGText.osd.copyWith(color: Colors.white70, fontSize: dense ? 11 : 12.5),
                    ),
            ),
            if (!dense && online)
              Positioned(
                right: pad + 2,
                top: pad + (dense ? 20 : 26),
                child: Text('${cam.fps} fps', style: VGText.osd.copyWith(fontSize: 11.5, color: Colors.white70)),
              ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap),
              ),
            ),
            if (action != null) Positioned(bottom: pad, right: pad + 18, child: action!),
          ],
        ),
      ),
    );
  }
}

/// The monitor's clock: date and time, updated every second.
class _OsdClock extends StatefulWidget {
  const _OsdClock({required this.style});
  final TextStyle style;
  @override
  State<_OsdClock> createState() => _OsdClockState();
}

class _OsdClockState extends State<_OsdClock> {
  static final _fmt = DateFormat('dd/MM/yyyy  HH:mm:ss');
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(_fmt.format(DateTime.now()), style: widget.style);
}

/// Red "LIVE" sign: the camera is live and detecting.
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key, this.dense = false});
  final bool dense;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: dense ? 5 : 7, vertical: dense ? 1.5 : 2.5),
    decoration: BoxDecoration(color: const Color(0xFFE5383B), borderRadius: BorderRadius.circular(4)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RecDot(size: dense ? 5 : 6, color: Colors.white),
        SizedBox(width: dense ? 4 : 5),
        Text(
          'LIVE',
          style: VGText.osd.copyWith(fontSize: dense ? 10 : 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.8),
        ),
      ],
    ),
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.online, required this.dense, this.viewOff = false, this.notInApp = false});
  final bool online;
  final bool dense;

  /// The camera is running but its picture is turned off on this phone.
  final bool viewOff;

  /// Live, but streams over RTSP or from a file, which the app cannot play.
  final bool notInApp;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 1.1,
          colors: online ? [const Color(0xFF1E3354), VG.monitor.sidebar] : [VG.monitor.muted, VG.monitor.sidebar],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              viewOff
                  ? Icons.visibility_off_outlined
                  : online
                  ? Icons.videocam_outlined
                  : Icons.videocam_off_outlined,
              color: VG.monitor.mutedForeground.withValues(alpha: viewOff ? 0.8 : 0.45),
              size: dense ? 24 : 32,
            ),
            if ((viewOff || notInApp) && !dense) ...[
              const SizedBox(height: 6),
              Text(
                viewOff ? 'Live view off' : 'Picture in web dashboard only',
                style: VGText.small.copyWith(color: VG.monitor.mutedForeground),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
