import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cameras whose live picture is turned off on this phone. It only stops this
/// phone from downloading the stream: the camera keeps running and detecting
/// for everyone else, and nothing is sent to the server.
class LiveViewOff extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void toggle(String cameraId) =>
      state = state.contains(cameraId) ? ({...state}..remove(cameraId)) : {...state, cameraId};
}

final liveViewOffProvider = NotifierProvider<LiveViewOff, Set<String>>(LiveViewOff.new);
