import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'network.dart';
import 'server_address.dart';

/// REST client for the VisionGuard FastAPI backend.
class VisionGuardApi {
  VisionGuardApi(this.baseUrl)
    : _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 20),
          headers: {'Content-Type': 'application/json'},
        ),
      ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Never send the sign-in token over plain HTTP in a release build.
          if (!isAllowedServerUrl(options.uri.toString())) {
            return handler.reject(
              DioException.connectionError(
                requestOptions: options,
                reason: httpsRequiredMessage,
                error: const InsecureServerAddress(),
              ),
            );
          }
          final token = Supabase.instance.client.auth.currentSession?.accessToken;
          if (token != null) options.headers['Authorization'] = 'Bearer $token';
          handler.next(options);
        },
      ),
    );
  }

  final String baseUrl;
  final Dio _dio;

  /// Tells the backend which channel an action came from (shown in notes).
  static const actionSource = 'mobile';

  /// Headers for media the backend serves (images, clips). The sign-in token
  /// goes only to the VisionGuard server itself, never to other hosts such as
  /// Cloudinary, and never over plain HTTP in a release build.
  Map<String, String> mediaHeaders(String url) {
    if (!_isOwnServer(url) || !isAllowedServerUrl(url)) return const {};
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    return token == null ? const {} : {'Authorization': 'Bearer $token'};
  }

  /// Same scheme, host and port as [baseUrl]. A plain prefix check would also
  /// match look-alike hosts such as `https://vision.example.com.evil.net`.
  bool _isOwnServer(String url) {
    final target = Uri.tryParse(url);
    final own = Uri.tryParse(baseUrl);
    return target != null &&
        own != null &&
        target.scheme == own.scheme &&
        target.host == own.host &&
        target.port == own.port;
  }

  /// Turns a relative media path such as `/detections/images/x.jpg` into a full URL.
  String? resolveUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return '$baseUrl${url.startsWith('/') ? '' : '/'}$url';
  }

  Future<bool> ping() async {
    try {
      final r = await _dio.get('/health', options: Options(receiveTimeout: const Duration(seconds: 4)));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<IncidentPage> listIncidents({
    int limit = 30,
    int offset = 0,
    String? status,
    String? severity,
    String? eventType,
    String? timePeriod,
  }) async {
    final r = await _dio.get(
      '/events',
      queryParameters: {
        'limit': limit,
        'offset': offset,
        'status': ?status,
        'severity': ?severity,
        'event_type': ?eventType,
        'time_period': ?timePeriod,
      },
    );
    return IncidentPage.fromJson(Map<String, dynamic>.from(r.data));
  }

  Future<Incident> getIncident(String id) async {
    final r = await _dio.get('/events/$id');
    return Incident.fromJson(Map<String, dynamic>.from(r.data));
  }

  Future<Evidence> getEvidence(String id) async {
    final r = await _dio.get('/events/$id/evidence');
    return Evidence.fromJson(Map<String, dynamic>.from(r.data));
  }

  Future<List<IncidentNote>> getNotes(String id) async {
    final r = await _dio.get('/events/$id/notes');
    return (r.data as List).map((e) => IncidentNote.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> addNote(String id, String content, String userName) =>
      _dio.post('/events/$id/notes', data: {'content': content, 'user_name': userName});

  Future<Incident> acknowledge(String id, String userName) async {
    final r = await _dio.put('/events/$id/acknowledge', data: {'user_name': userName, 'source': actionSource});
    return Incident.fromJson(Map<String, dynamic>.from(r.data));
  }

  Future<Incident> resolve(String id, {required String userName, required String resolution, String? note}) async {
    final r = await _dio.put(
      '/events/$id/resolve',
      data: {
        'user_name': userName,
        'resolution': resolution,
        if (note != null && note.trim().isNotEmpty) 'content': note.trim(),
        'source': actionSource,
      },
    );
    return Incident.fromJson(Map<String, dynamic>.from(r.data));
  }

  Future<List<CameraInfo>> listCameras() async {
    final r = await _dio.get('/cameras');
    final data = r.data;
    final list = data is List ? data : (data['cameras'] as List? ?? const []);
    return list.map((e) => CameraInfo.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  /// Targets shown in the analytics performance table. Falls back to the
  /// backend's defaults if settings can't be read.
  Future<PerformanceTargets> getPerformanceTargets() async {
    try {
      final r = await _dio.get('/settings');
      return r.data is Map
          ? PerformanceTargets.fromSettings(Map<String, dynamic>.from(r.data))
          : const PerformanceTargets();
    } on DioException {
      return const PerformanceTargets();
    }
  }

  /// Registers this phone's push token for the signed-in user. The backend
  /// only sends incident push notifications to registered, approved users.
  Future<void> registerPushDevice(String token, String platform) =>
      _dio.post('/api/v1/push/devices', data: {'token': token, 'platform': platform});

  Future<void> unregisterPushDevice(String token) =>
      _dio.post('/api/v1/push/devices/unregister', data: {'token': token});
}

/// True when the server could not be reached at all (as opposed to an error answer).
bool isConnectionError(Object error) =>
    error is DioException &&
    (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        (error.type == DioExceptionType.unknown && error.response == null));

/// A short, human-readable message for an error thrown by [VisionGuardApi].
String describeError(Object error) {
  if (error is DioException) {
    if (error.error is InsecureServerAddress) return httpsRequiredMessage;
    final detail = error.response?.data is Map ? error.response?.data['detail'] : null;
    if (detail != null) return '$detail';
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.connectionError:
        return allowPlainHttp
            ? 'Cannot reach the VisionGuard server. Check the server address in Settings '
                  'and that the phone is on the same Wi-Fi.'
            : 'Cannot reach the VisionGuard server. Check your internet connection and the '
                  'server address in Settings.';
      case DioExceptionType.receiveTimeout:
        return 'The server took too long to answer.';
      default:
        return error.message ?? 'Request failed';
    }
  }
  // Supabase's own text here is a raw exception that also shows its address.
  if (error is AuthRetryableFetchException) return signInUnreachableMessage;
  if (isNetworkError(error)) return noConnectionMessage;
  if (error is AuthException) return error.message;
  if (error is PostgrestException) return error.message;
  return error.toString();
}
