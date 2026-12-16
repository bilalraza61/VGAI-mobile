import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

/// Plays an MJPEG (multipart JPEG) HTTP stream, such as the IP Webcam app's
/// `http://<phone-ip>:8080/video`. Reports the frame aspect ratio once known.
class MjpegView extends StatefulWidget {
  const MjpegView({super.key, required this.url, this.onAspectRatio, this.overlay, this.compact = false});
  final String url;

  /// Small tile mode: fills its box (cover) and shows a short status instead of
  /// the error text, which does not fit in a thumbnail.
  final bool compact;
  final ValueChanged<double>? onAspectRatio;

  /// Painted exactly over the displayed frame.
  final Widget? overlay;

  @override
  State<MjpegView> createState() => _MjpegViewState();
}

class _MjpegViewState extends State<MjpegView> {
  http.Client? _client;
  StreamSubscription<List<int>>? _sub;
  Uint8List? _frame;
  double? _aspect;
  String? _error;
  Timer? _retry;

  // Growable receive buffer.
  Uint8List _buf = Uint8List(256 * 1024);
  int _len = 0;
  int _start = -1; // index of the current frame's SOI marker

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(MjpegView old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _disconnect();
      _frame = null;
      _aspect = null;
      _connect();
    }
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  void _disconnect() {
    _retry?.cancel();
    _sub?.cancel();
    _client?.close();
    _sub = null;
    _client = null;
    _len = 0;
    _start = -1;
  }

  Future<void> _connect() async {
    setState(() => _error = null);
    final client = http.Client();
    _client = client;
    try {
      final res = await client.send(http.Request('GET', Uri.parse(widget.url))).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      _sub = res.stream.listen(_onChunk, onError: _onFail, onDone: () => _onFail('Stream ended'));
    } catch (e) {
      _onFail(e);
    }
  }

  void _onFail(Object e) {
    if (!mounted) return;
    _disconnect();
    setState(() => _error = '$e');
    _retry = Timer(const Duration(seconds: 4), () {
      if (mounted) _connect();
    });
  }

  void _onChunk(List<int> chunk) {
    if (_len + chunk.length > _buf.length) {
      final bigger = Uint8List((_len + chunk.length) * 2);
      bigger.setRange(0, _len, _buf);
      _buf = bigger;
    }
    final scanFrom = _len == 0 ? 0 : _len - 1; // a marker can straddle chunks
    _buf.setRange(_len, _len + chunk.length, chunk);
    _len += chunk.length;

    Uint8List? latest;
    var consumed = 0;
    for (var i = scanFrom; i < _len - 1; i++) {
      if (_buf[i] != 0xFF) continue;
      final next = _buf[i + 1];
      if (next == 0xD8 && _start < 0) {
        _start = i;
      } else if (next == 0xD9 && _start >= 0) {
        latest = Uint8List.fromList(Uint8List.sublistView(_buf, _start, i + 2));
        _start = -1;
        consumed = i + 2;
      }
    }

    // Drop bytes before the current partial frame so the buffer stays small.
    final keepFrom = _start >= 0 ? _start : (consumed > 0 ? consumed : _len);
    if (keepFrom > 0) {
      _buf.setRange(0, _len - keepFrom, _buf, keepFrom);
      _len -= keepFrom;
      if (_start >= 0) _start -= keepFrom;
    }
    // Guard against a stream that never closes a frame.
    if (_len > 8 * 1024 * 1024) {
      _len = 0;
      _start = -1;
    }

    if (latest != null && mounted) {
      if (_aspect == null) _readAspect(latest);
      setState(() {
        _frame = latest;
        _error = null;
      });
    }
  }

  Future<void> _readAspect(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final info = await codec.getNextFrame();
      final a = info.image.width / info.image.height;
      info.image.dispose();
      if (!mounted) return;
      setState(() => _aspect = a);
      widget.onAspectRatio?.call(a);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      return ColoredBox(
        color: Colors.black,
        child: _frame == null
            ? Center(
                child: _error == null
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.videocam_off_outlined, color: Colors.white38, size: 22),
              )
            : Image.memory(_frame!, gaplessPlayback: true, fit: BoxFit.cover),
      );
    }
    if (_frame == null) {
      return ColoredBox(
        color: Colors.black,
        child: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Feed unavailable, retrying…\n$_error',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
        ),
      );
    }
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: _aspect ?? 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(_frame!, gaplessPlayback: true, fit: BoxFit.fill),
              ?widget.overlay,
            ],
          ),
        ),
      ),
    );
  }
}
