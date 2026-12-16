import 'package:flutter/foundation.dart';

/// Build-time configuration, supplied with
/// `flutter run --dart-define-from-file=env.json` (see env.example.json).
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Default backend address. Can be changed at runtime from Settings,
  /// because the PC's Wi-Fi IP changes between networks.
  static const defaultApiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://192.168.1.10:8000');

  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');

  /// Firebase gives the iPhone app its own app ID. Leave empty to keep push
  /// off on iPhone (it also needs an APNs key in Firebase, which requires a
  /// paid Apple Developer account).
  static const firebaseIosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');

  /// The Firebase app ID for the platform this build runs on.
  static String get platformFirebaseAppId =>
      defaultTargetPlatform == TargetPlatform.iOS ? firebaseIosAppId : firebaseAppId;
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  /// FCM topic the alerts worker publishes to. Must match VG_FCM_TOPIC.
  static const pushTopic = String.fromEnvironment('FCM_TOPIC', defaultValue: 'visionguard_alerts');

  static bool get hasSupabase => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  static bool get hasFirebase =>
      firebaseApiKey.isNotEmpty &&
      platformFirebaseAppId.isNotEmpty &&
      firebaseSenderId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;
}
