// Token API on purpose: the backend sends to FCM tokens. The newer opt-in
// installation-ID mode (register/onRegistered) is not used.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart' show Color;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'env.dart';

/// Where push stands on this phone, for the Settings screen.
enum PushState {
  /// The build has no Firebase settings (or none for this platform).
  notConfigured,

  /// The user turned push off in Settings.
  off,

  /// The phone's notification permission is off.
  blocked,

  /// Registered with the backend; incidents arrive even when the app is closed.
  on,

  /// Not registered yet (signed out, or the server could not be reached).
  waiting,
}

/// Firebase Cloud Messaging with per-phone tokens.
///
/// After an approved user signs in, this phone's FCM token is registered with
/// the backend, which sends incident notifications only to registered tokens.
/// There is no shared topic, so pulling the Firebase config out of the app
/// file is not enough to receive alerts. On sign-out the token is removed from
/// the backend and deleted at Firebase, so it stops working even if the
/// server could not be reached.
///
/// Android and iOS show the notification when the app is in the background or
/// closed. While the app is open, critical incidents still pop up as a phone
/// notification; other severities show only as in-app banners from the live feed.
class PushService {
  PushService._();
  static final instance = PushService._();

  static const _enabledKey = 'push_enabled';

  bool _ready = false;
  bool _signedIn = false;
  bool _registered = false;
  bool _blocked = false;
  Timer? _retry;
  int _attempt = 0;

  /// Waits between tries when this phone could not get a push token or reach
  /// the server (the first try on a fresh install can fail). After the last
  /// one it tries again on the next app start.
  static const _retryDelays = [
    Duration(seconds: 5),
    Duration(seconds: 30),
    Duration(minutes: 2),
    Duration(minutes: 10),
  ];
  SharedPreferences? _prefs;
  VisionGuardApi Function()? _api;
  StreamSubscription<String>? _tokenRefresh;
  final _openedEvents = StreamController<String>.broadcast();
  final _changes = StreamController<void>.broadcast();
  String? _initialEventId;

  /// True when Firebase is configured and initialised.
  bool get isAvailable => _ready;

  bool get isEnabled => _prefs?.getBool(_enabledKey) ?? true;

  PushState get state {
    if (!_ready) return PushState.notConfigured;
    if (!isEnabled) return PushState.off;
    if (_blocked) return PushState.blocked;
    return _registered ? PushState.on : PushState.waiting;
  }

  /// Fires when [state] may have changed.
  Stream<void> get changes => _changes.stream;

  /// Incident IDs from notifications the user tapped.
  Stream<String> get openedEvents => _openedEvents.stream;

  /// The incident from the notification that launched the app, read once.
  String? takeInitialEventId() {
    final id = _initialEventId;
    _initialEventId = null;
    return id;
  }

  /// How to reach the backend. Read on each call, so a changed server address is used.
  void attachApi(VisionGuardApi Function() api) {
    _api = api;
    // Sign-in may have finished before the app attached the API.
    if (_signedIn && !_registered) unawaited(onSignedIn());
  }

  static String get _platform => defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    if (!Env.hasFirebase) {
      debugPrint('[Push] Firebase not configured for this platform; push notifications disabled.');
      return;
    }
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: Env.firebaseApiKey,
          appId: Env.platformFirebaseAppId,
          messagingSenderId: Env.firebaseSenderId,
          projectId: Env.firebaseProjectId,
          iosBundleId: Env.iosBundleId,
        ),
      );
      _ready = true;

      final initial = await FirebaseMessaging.instance.getInitialMessage();
      _initialEventId = _eventIdOf(initial);
      FirebaseMessaging.onMessageOpenedApp.listen((m) {
        final id = _eventIdOf(m);
        if (id != null) _openedEvents.add(id);
      });
      _tokenRefresh = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
        if (_signedIn && isEnabled) unawaited(_register(token));
      });
      await _initForegroundAlerts();
    } catch (e) {
      debugPrint('[Push] Firebase init failed: $e');
    }
  }

  final _local = FlutterLocalNotificationsPlugin();

  /// Phones don't show a push while its app is open, so critical incidents
  /// that arrive then are shown as a local notification instead.
  Future<void> _initForegroundAlerts() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_vg'),
        // Permission is asked once by Firebase Messaging after sign-in.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final id = r.payload;
        if (id != null && id.isNotEmpty) _openedEvents.add(id);
      },
    );
    FirebaseMessaging.onMessage.listen((m) {
      if (_signedIn && isEnabled && isForegroundAlert(m.data)) unawaited(_showForeground(m));
    });
  }

  /// Which pushes also pop up while the app is open.
  @visibleForTesting
  static bool isForegroundAlert(Map<String, dynamic> data) => data['severity'] == 'critical';

  Future<void> _showForeground(RemoteMessage m) async {
    final id = _eventIdOf(m);
    try {
      await _local.show(
        id: (id ?? m.messageId ?? '').hashCode & 0x7fffffff,
        title: m.notification?.title ?? 'Critical incident',
        body: m.notification?.body ?? 'Tap to review.',
        payload: id,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'incident_alerts',
            'Incident alerts',
            channelDescription: 'Weapon, fire and fall detections from your cameras',
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_stat_vg',
            color: Color(0xFFE5484D),
            visibility: NotificationVisibility.private,
            category: AndroidNotificationCategory.alarm,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentSound: true,
            threadIdentifier: 'incidents',
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[Push] Could not show the alert while the app is open: $e');
    }
  }

  String? _eventIdOf(RemoteMessage? m) {
    final id = m?.data['event_id'];
    return (id is String && id.isNotEmpty) ? id : null;
  }

  /// Called when an approved user is signed in, on every app start. Each call
  /// also tells the backend this phone is still in use (tokens expire after 7 days).
  Future<void> onSignedIn() {
    _attempt = 0;
    return _turnOn();
  }

  Future<void> _turnOn() async {
    _retry?.cancel();
    _signedIn = true;
    if (!_ready || !isEnabled) return _notify();
    try {
      final perm = await FirebaseMessaging.instance.requestPermission();
      _blocked = perm.authorizationStatus == AuthorizationStatus.denied;
      if (_blocked) return _notify();
      final token = await _token();
      if (token != null) await _register(token);
    } catch (e) {
      debugPrint('[Push] Could not turn on push: $e');
    }
    if (_registered) {
      _attempt = 0;
    } else {
      _scheduleRetry();
    }
    _notify();
  }

  void _scheduleRetry() {
    if (_attempt >= _retryDelays.length) {
      debugPrint('[Push] Still not registered; will try again on the next app start.');
      return;
    }
    final delay = _retryDelays[_attempt++];
    debugPrint('[Push] Trying again in ${delay.inSeconds}s.');
    _retry = Timer(delay, () {
      if (_signedIn && isEnabled && !_registered) unawaited(_turnOn());
    });
  }

  Future<void> onSignedOut() async {
    _signedIn = false;
    await _unregister();
  }

  /// The address of the server changed: register with the new one.
  Future<void> onServerChanged() async {
    _registered = false;
    if (_signedIn) await onSignedIn();
  }

  Future<void> setEnabled(bool enabled) async {
    await _prefs?.setBool(_enabledKey, enabled);
    if (enabled) {
      await onSignedIn();
    } else {
      await _unregister();
    }
  }

  /// On iPhone the FCM token needs the APNs token first, which can take a moment.
  Future<String?> _token() async {
    final fcm = FirebaseMessaging.instance;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      for (var i = 0; i < 5 && await fcm.getAPNSToken() == null; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (await fcm.getAPNSToken() == null) {
        debugPrint('[Push] No APNs token yet; will register when Firebase refreshes the token.');
        return null;
      }
    }
    return fcm.getToken();
  }

  Future<void> _register(String token) async {
    final api = _api?.call();
    if (api == null) return;
    try {
      await api.registerPushDevice(token, _platform);
      _registered = true;
    } catch (e) {
      _registered = false;
      debugPrint('[Push] Could not register this phone with the server: $e');
    }
    _notify();
  }

  Future<void> _unregister() async {
    _retry?.cancel();
    _registered = false;
    _notify();
    if (!_ready) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _api?.call().unregisterPushDevice(token);
    } catch (e) {
      debugPrint('[Push] Could not remove this phone from the server: $e');
    }
    try {
      // Kills the token at Firebase too, so it stops working even if the server was offline.
      await FirebaseMessaging.instance.deleteToken();
    } catch (e) {
      debugPrint('[Push] Could not delete the push token: $e');
    }
  }

  void _notify() => _changes.add(null);

  @visibleForTesting
  Future<void> dispose() async {
    _retry?.cancel();
    await _tokenRefresh?.cancel();
  }
}
