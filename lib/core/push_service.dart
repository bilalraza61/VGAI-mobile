import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'env.dart';

/// Firebase Cloud Messaging. The alerts worker publishes every incident to the
/// topic [Env.pushTopic]; this device subscribes after an approved user signs in.
///
/// Notifications are shown by Android when the app is in the background or closed.
/// While the app is open, in-app banners come from the live feed instead.
class PushService {
  PushService._();
  static final instance = PushService._();

  static const _enabledKey = 'push_enabled';

  bool _ready = false;
  SharedPreferences? _prefs;
  final _openedEvents = StreamController<String>.broadcast();
  String? _initialEventId;

  /// True when Firebase is configured and initialised.
  bool get isAvailable => _ready;

  bool get isEnabled => _prefs?.getBool(_enabledKey) ?? true;

  /// Incident IDs from notifications the user tapped.
  Stream<String> get openedEvents => _openedEvents.stream;

  /// The incident from the notification that launched the app, read once.
  String? takeInitialEventId() {
    final id = _initialEventId;
    _initialEventId = null;
    return id;
  }

  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    if (!Env.hasFirebase) {
      debugPrint('[Push] Firebase not configured; push notifications disabled.');
      return;
    }
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: Env.firebaseApiKey,
          appId: Env.platformFirebaseAppId,
          messagingSenderId: Env.firebaseSenderId,
          projectId: Env.firebaseProjectId,
        ),
      );
      _ready = true;

      final initial = await FirebaseMessaging.instance.getInitialMessage();
      _initialEventId = _eventIdOf(initial);
      FirebaseMessaging.onMessageOpenedApp.listen((m) {
        final id = _eventIdOf(m);
        if (id != null) _openedEvents.add(id);
      });
    } catch (e) {
      debugPrint('[Push] Firebase init failed: $e');
    }
  }

  String? _eventIdOf(RemoteMessage? m) {
    final id = m?.data['event_id'];
    return (id is String && id.isNotEmpty) ? id : null;
  }

  Future<void> onSignedIn() async {
    if (!_ready || !isEnabled) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      await FirebaseMessaging.instance.subscribeToTopic(Env.pushTopic);
    } catch (e) {
      debugPrint('[Push] Subscribe failed: $e');
    }
  }

  Future<void> onSignedOut() async {
    if (!_ready) return;
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(Env.pushTopic);
    } catch (e) {
      debugPrint('[Push] Unsubscribe failed: $e');
    }
  }

  Future<void> setEnabled(bool enabled) async {
    await _prefs?.setBool(_enabledKey, enabled);
    if (!_ready) return;
    if (enabled) {
      await onSignedIn();
    } else {
      await onSignedOut();
    }
  }
}
