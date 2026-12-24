// Data models mirroring the VisionGuard FastAPI responses.
// Parsing is defensive: the backend returns loosely typed dicts in places.

double _d(Object? v, [double fallback = 0]) => v is num ? v.toDouble() : double.tryParse('$v') ?? fallback;

double? _dn(Object? v) => v == null ? null : _d(v);

int _i(Object? v, [int fallback = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? fallback;

String? _s(Object? v) => v?.toString();

Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> _list(Object? v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : const [];

DateTime _epoch(double seconds) => DateTime.fromMillisecondsSinceEpoch((seconds * 1000).round());

class Incident {
  Incident({
    required this.id,
    required this.cameraId,
    required this.eventType,
    required this.severity,
    required this.startTs,
    required this.endTs,
    required this.confidence,
    required this.createdAt,
    required this.status,
    this.modelVersion,
    this.snapshotUrl,
    this.clipUrl,
    this.acknowledgedBy,
    this.acknowledgedAt,
    this.resolvedBy,
    this.resolvedAt,
    this.resolution,
  });

  final String id;
  final String cameraId;
  final String eventType;
  final String severity;
  final double startTs;
  final double endTs;
  final double confidence;
  final double createdAt;
  final String status; // active | acknowledged | resolved
  final String? modelVersion;
  final String? snapshotUrl;
  final String? clipUrl;
  final String? acknowledgedBy;
  final double? acknowledgedAt;
  final String? resolvedBy;
  final double? resolvedAt;
  final String? resolution;

  DateTime get startTime => _epoch(startTs);
  DateTime? get acknowledgedTime => acknowledgedAt == null ? null : _epoch(acknowledgedAt!);
  DateTime? get resolvedTime => resolvedAt == null ? null : _epoch(resolvedAt!);

  bool get isActive => status == 'active';
  bool get isResolved => status == 'resolved';

  factory Incident.fromJson(Map<String, dynamic> j) => Incident(
    id: '${j['id']}',
    cameraId: _s(j['camera_id']) ?? 'unknown',
    eventType: _s(j['event_type']) ?? 'unknown',
    severity: (_s(j['severity']) ?? 'medium').toLowerCase(),
    startTs: _d(j['start_ts']),
    endTs: _d(j['end_ts']),
    confidence: _d(j['confidence']),
    createdAt: _d(j['created_at']),
    status: (_s(j['status']) ?? 'active').toLowerCase(),
    modelVersion: _s(j['model_version']),
    snapshotUrl: _s(j['snapshot_url']),
    clipUrl: _s(j['clip_url']),
    acknowledgedBy: _s(j['acknowledged_by']),
    acknowledgedAt: _dn(j['acknowledged_at']),
    resolvedBy: _s(j['resolved_by']),
    resolvedAt: _dn(j['resolved_at']),
    resolution: _s(j['resolution']),
  );
}

class IncidentPage {
  IncidentPage({required this.total, required this.events});
  final int total;
  final List<Incident> events;

  static final empty = IncidentPage(total: 0, events: const []);

  factory IncidentPage.fromJson(Map<String, dynamic> j) =>
      IncidentPage(total: _i(j['total']), events: _list(j['events']).map(Incident.fromJson).toList());
}

class Evidence {
  Evidence({this.snapshotUrl, this.clipUrl, this.clipStatus, this.clipError});
  final String? snapshotUrl;
  final String? clipUrl;
  final String? clipStatus; // pending | ready | failed ...
  final String? clipError;

  factory Evidence.fromJson(Map<String, dynamic> j) => Evidence(
    snapshotUrl: _s(j['snapshot_url']),
    clipUrl: _s(j['clip_url']),
    clipStatus: _s(j['clip_status']),
    clipError: _s(j['clip_error']),
  );
}

class IncidentNote {
  IncidentNote({required this.id, required this.content, required this.createdAt, required this.userName});
  final String id;
  final String content;
  final double createdAt;
  final String userName;

  DateTime get time => _epoch(createdAt);

  /// Notes written by the backend look like "[System:dashboard] Jane".
  bool get isSystem => userName.startsWith('[System');

  String get displayName => userName.replaceFirst(RegExp(r'^\[System:[^\]]*\]\s*'), '');

  factory IncidentNote.fromJson(Map<String, dynamic> j) => IncidentNote(
    id: '${j['id']}',
    content: _s(j['content']) ?? '',
    createdAt: _d(j['created_at']),
    userName: _s(j['user_name']) ?? 'Unknown',
  );
}

class CameraInfo {
  CameraInfo({
    required this.id,
    required this.name,
    required this.source,
    required this.status,
    required this.fps,
    required this.enabled,
    this.zoneId,
  });
  final String id;
  final String name;
  final String source;
  final String status; // online | offline
  final int fps;
  final bool enabled;
  final String? zoneId;

  bool get isOnline => status == 'online';
  bool get isHttpStream => source.startsWith('http://') || source.startsWith('https://');

  factory CameraInfo.fromJson(Map<String, dynamic> j) => CameraInfo(
    id: '${j['id'] ?? j['camera_id']}',
    name: _s(j['name']) ?? '${j['id']}',
    source: _s(j['source']) ?? '',
    status: (_s(j['status']) ?? 'offline').toLowerCase(),
    fps: _i(j['fps'], 5),
    enabled: j['enabled'] != false,
    zoneId: _s(j['zone_id']),
  );
}

/// One point of the backend's recent-confidence trend (last 15 events).
class ConfidencePoint {
  ConfidencePoint({required this.eventType, required this.confidence, required this.time});
  final String eventType;

  /// 0..1
  final double confidence;
  final DateTime time;

  factory ConfidencePoint.fromJson(Map<String, dynamic> j) => ConfidencePoint(
    eventType: _s(j['event_type']) ?? 'unknown',
    confidence: _d(j['confidence']).clamp(0.0, 1.0),
    time: _epoch(_d(j['created_at'])),
  );
}

class EventStats {
  EventStats({
    required this.totalEvents,
    required this.byType,
    required this.bySeverity,
    required this.avgConfidence,
    this.confidenceHistory = const [],
    this.avgProcessingDelay = 0,
    this.falsePositiveRate = 0,
  });
  final int totalEvents;
  final Map<String, int> byType;

  /// Counts of events that are not yet resolved, per severity.
  final Map<String, int> bySeverity;
  final double avgConfidence;

  /// Oldest first.
  final List<ConfidencePoint> confidenceHistory;

  /// Average camera-to-database delay of the last 50 events, in seconds.
  final double avgProcessingDelay;

  /// Percent of events below 50% confidence (the backend's false-positive proxy).
  final double falsePositiveRate;

  int get openTotal => bySeverity.values.fold(0, (a, b) => a + b);

  static final empty = EventStats(totalEvents: 0, byType: const {}, bySeverity: const {}, avgConfidence: 0);

  factory EventStats.fromJson(Map<String, dynamic> j) => EventStats(
    totalEvents: _i(j['total_events']),
    byType: _map(j['by_type']).map((k, v) => MapEntry(k, _i(v))),
    bySeverity: _map(j['by_severity']).map((k, v) => MapEntry(k.toLowerCase(), _i(v))),
    avgConfidence: _d(j['avg_confidence']),
    confidenceHistory: _list(j['confidence_history']).map(ConfidencePoint.fromJson).toList(),
    avgProcessingDelay: _d(j['avg_processing_delay']),
    falsePositiveRate: _d(j['false_positive_rate']),
  );
}

/// Performance targets from the backend's settings (`cameras` section).
class PerformanceTargets {
  const PerformanceTargets({
    this.latencyMs = 500,
    this.fpsCap = 15,
    this.memoryGb = 8,
    this.falsePositiveRate = 5,
  });
  final double latencyMs;
  final double fpsCap;
  final double memoryGb;
  final double falsePositiveRate;

  factory PerformanceTargets.fromSettings(Map<String, dynamic> settings) {
    final c = _map(settings['cameras']);
    const d = PerformanceTargets();
    double pick(String key, double fallback) {
      final v = _d(c[key], fallback);
      return v > 0 ? v : fallback;
    }

    return PerformanceTargets(
      latencyMs: pick('targetLatencyMs', d.latencyMs),
      fpsCap: pick('globalFpsTarget', d.fpsCap),
      memoryGb: pick('targetMemoryGb', d.memoryGb),
      falsePositiveRate: pick('targetFalsePositiveRate', d.falsePositiveRate),
    );
  }
}

class ComponentState {
  ComponentState(this.name, this.status);
  final String name;
  final String status; // running | stopped | degraded | error
}

class SystemStatus {
  SystemStatus({
    required this.status,
    required this.uptimeSeconds,
    required this.cpuUsage,
    required this.memoryUsedGb,
    required this.memoryTotalGb,
    required this.components,
    this.runningCameras = 0,
    this.processingFps = 0,
  });
  final String status;
  final double uptimeSeconds;
  final double cpuUsage;
  final double memoryUsedGb;
  final double memoryTotalGb;
  final List<ComponentState> components;

  /// Enabled cameras that are producing frames.
  final int runningCameras;

  /// Sum of the actual FPS of running cameras.
  final double processingFps;

  factory SystemStatus.fromJson(Map<String, dynamic> j) {
    final comps = _map(j['components']);
    final camMap = _map(_map(_map(comps['cameras'])['details'])['cameras']);
    final running = camMap.values
        .map(_map)
        .where((c) => c['is_running'] == true && c['enabled'] == true)
        .toList();
    return SystemStatus(
      status: _s(j['status']) ?? 'unknown',
      uptimeSeconds: _d(j['uptime_seconds']),
      cpuUsage: _d(j['cpu_usage']),
      memoryUsedGb: _d(j['memory_used_gb']),
      memoryTotalGb: _d(j['memory_total_gb']),
      components: comps.entries.map((e) {
        final c = _map(e.value);
        return ComponentState(_s(c['name']) ?? e.key, _s(c['status']) ?? 'unknown');
      }).toList(),
      runningCameras: running.length,
      processingFps: running.fold(0.0, (sum, c) => sum + _d(c['fps_actual'])),
    );
  }
}

/// One live detection box. `bbox` is [x1, y1, x2, y2] in 640x640 model space.
class LiveBox {
  LiveBox({
    required this.model,
    required this.confidence,
    required this.cameraId,
    required this.bbox,
    required this.ageSeconds,
  });
  final String model;
  final double confidence;
  final String cameraId;
  final List<double> bbox;
  final double ageSeconds;

  factory LiveBox.fromJson(Map<String, dynamic> j) => LiveBox(
    model: _s(j['model']) ?? 'unknown',
    confidence: _d(j['confidence']),
    cameraId: _s(j['camera_id']) ?? '',
    bbox: (j['bbox'] is List) ? (j['bbox'] as List).map((e) => _d(e)).toList() : const [],
    ageSeconds: _d(j['age_seconds']),
  );
}

/// One frame of the backend's `/stream/global` server-sent events feed.
class LiveSnapshot {
  LiveSnapshot({
    required this.status,
    required this.cameras,
    required this.stats,
    required this.recentEvents,
    required this.activeEvents,
    required this.boxes,
    required this.receivedAt,
  });
  final SystemStatus? status;
  final List<CameraInfo> cameras;
  final EventStats stats;
  final IncidentPage recentEvents;
  final IncidentPage activeEvents;
  final List<LiveBox> boxes;
  final DateTime receivedAt;

  factory LiveSnapshot.fromJson(Map<String, dynamic> j) {
    final cams = j['cameras'];
    return LiveSnapshot(
      status: j['status'] is Map ? SystemStatus.fromJson(_map(j['status'])) : null,
      cameras: cams is List
          ? _list(cams).map(CameraInfo.fromJson).toList()
          : _list(_map(cams)['cameras']).map(CameraInfo.fromJson).toList(),
      stats: j['stats'] is Map ? EventStats.fromJson(_map(j['stats'])) : EventStats.empty,
      recentEvents: j['recentEvents'] is Map
          ? IncidentPage.fromJson(_map(j['recentEvents']))
          : IncidentPage.empty,
      activeEvents: j['activeEvents'] is Map
          ? IncidentPage.fromJson(_map(j['activeEvents']))
          : IncidentPage.empty,
      boxes: _list(_map(j['boxes'])['boxes']).map(LiveBox.fromJson).toList(),
      receivedAt: DateTime.now(),
    );
  }
}

class UserProfile {
  UserProfile({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.status,
  });
  final String id;
  final String email;
  final String name;
  final String role; // admin | manager | officer | viewer
  final String status; // active | inactive

  bool get isActive => status == 'active';
  bool get canHandleIncidents => role != 'viewer';
  bool get isAdmin => role == 'admin';

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    id: '${j['id']}',
    email: _s(j['email']) ?? '',
    name: _s(j['name']) ?? (_s(j['email']) ?? 'User').split('@').first,
    role: (_s(j['role']) ?? 'viewer').toLowerCase(),
    status: (_s(j['status']) ?? 'inactive').toLowerCase(),
  );
}

/// Live cameras first, then the rest; each group keeps the server's order.
List<CameraInfo> liveFirst(List<CameraInfo> cams) => [
  ...cams.where((c) => c.isOnline),
  ...cams.where((c) => !c.isOnline),
];

/// Overall health in plain words. The app shows this instead of CPU and memory,
/// which stay on the web dashboard.
enum HealthLevel { ok, issues, down, unknown }

HealthLevel healthLevel(String status) => switch (status) {
  'healthy' => HealthLevel.ok,
  'degraded' => HealthLevel.issues,
  'unhealthy' => HealthLevel.down,
  _ => HealthLevel.unknown,
};

/// One service in the health sheet, named for a guard, not an engineer.
class ServiceLine {
  const ServiceLine(this.label, this.state, this.level);
  final String label;
  final String state;
  final HealthLevel level;
}

List<ServiceLine> serviceLines(SystemStatus s) => [
  for (final c in s.components) _serviceLine(c),
];

ServiceLine _serviceLine(ComponentState c) {
  final name = c.name.toLowerCase();
  if (name.contains('classification') || name == 'ecs') {
    return c.status == 'running'
        ? const ServiceLine('Detection', 'Working', HealthLevel.ok)
        : const ServiceLine('Detection', 'Stopped', HealthLevel.issues);
  }
  if (name.contains('redis')) {
    return c.status == 'connected'
        ? const ServiceLine('Alert delivery', 'Working', HealthLevel.ok)
        : const ServiceLine('Alert delivery', 'Not connected', HealthLevel.down);
  }
  if (name.contains('camera')) {
    final m = RegExp(r'^(\d+)/(\d+)').firstMatch(c.status);
    if (m == null) return ServiceLine('Cameras', c.status, HealthLevel.unknown);
    final running = int.parse(m.group(1)!), total = int.parse(m.group(2)!);
    if (total == 0) return const ServiceLine('Cameras', 'None added', HealthLevel.unknown);
    return ServiceLine(
      'Cameras',
      running == total ? 'All $total running' : '$running of $total running',
      running == total ? HealthLevel.ok : HealthLevel.issues,
    );
  }
  final ok = const {'running', 'connected', 'healthy'}.contains(c.status);
  return ServiceLine(c.name, ok ? 'Working' : c.status, ok ? HealthLevel.ok : HealthLevel.issues);
}

/// The worst of the server's own verdict and each service, so stopped cameras
/// never show as "All systems working".
HealthLevel overallHealth(SystemStatus s) {
  const rank = {HealthLevel.unknown: 0, HealthLevel.ok: 1, HealthLevel.issues: 2, HealthLevel.down: 3};
  var worst = healthLevel(s.status);
  for (final l in serviceLines(s)) {
    if (l.level != HealthLevel.unknown && rank[l.level]! > rank[worst]!) worst = l.level;
  }
  return worst;
}
