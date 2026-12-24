import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'api_client.dart';
import 'env.dart';
import 'server_address.dart';
import 'sse_client.dart';

/// Overridden in main() with the loaded instance.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

const _serverUrlKey = 'server_url';

/// The backend address, editable in Settings (the PC's LAN IP changes).
class ServerUrlNotifier extends Notifier<String> {
  @override
  String build() => ref.watch(prefsProvider).getString(_serverUrlKey) ?? Env.defaultApiUrl;

  /// Throws a [FormatException] with a message for the user if [url] can't be used.
  Future<void> set(String url) async {
    final clean = normalizeServerUrl(url);
    await ref.read(prefsProvider).setString(_serverUrlKey, clean);
    state = clean;
  }
}

final serverUrlProvider = NotifierProvider<ServerUrlNotifier, String>(ServerUrlNotifier.new);

final apiProvider = Provider<VisionGuardApi>((ref) => VisionGuardApi(ref.watch(serverUrlProvider)));

/// Live state of the backend connection, as seen by the SSE feed.
class LiveState {
  const LiveState({this.snapshot, this.error});
  final LiveSnapshot? snapshot;

  /// Set when the last connection attempt failed; [snapshot] keeps the last good data.
  final String? error;

  bool get connected => error == null && snapshot != null;
}

/// The backend's `/stream/global` feed: status, cameras, stats, recent
/// incidents and live boxes, refreshed every 1.5 seconds.
final liveProvider = StreamProvider.autoDispose<LiveState>((ref) async* {
  final base = ref.watch(serverUrlProvider);
  if (!isAllowedServerUrl(base)) {
    yield const LiveState(error: httpsRequiredMessage);
    return;
  }
  LiveSnapshot? last;
  final stream = sseJsonStream(
    Uri.parse('$base/stream/global'),
    token: () => Supabase.instance.client.auth.currentSession?.accessToken,
  );
  await for (final payload in stream) {
    final err = payload['__connection_error'];
    if (err != null) {
      yield LiveState(snapshot: last, error: '$err');
    } else {
      last = LiveSnapshot.fromJson(payload);
      yield LiveState(snapshot: last);
    }
  }
});

final performanceTargetsProvider = FutureProvider.autoDispose<PerformanceTargets>(
  (ref) => ref.watch(apiProvider).getPerformanceTargets(),
);

final incidentProvider = FutureProvider.autoDispose.family<Incident, String>(
  (ref, id) => ref.watch(apiProvider).getIncident(id),
);

final evidenceProvider = FutureProvider.autoDispose.family<Evidence, String>(
  (ref, id) => ref.watch(apiProvider).getEvidence(id),
);

final notesProvider = FutureProvider.autoDispose.family<List<IncidentNote>, String>(
  (ref, id) => ref.watch(apiProvider).getNotes(id),
);
