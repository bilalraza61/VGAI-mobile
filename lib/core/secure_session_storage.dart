import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps the Supabase session (access + refresh token) in the Android
/// Keystore / iOS Keychain instead of plain SharedPreferences.
class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();

  static const _key = 'vg_supabase_session';
  static const _storage = FlutterSecureStorage();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _key);

  @override
  Future<String?> accessToken() => _storage.read(key: _key);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);

  /// True if the stored value is readable JSON (guards against keystore resets).
  static Future<bool> isHealthy() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return true;
      jsonDecode(raw);
      return true;
    } catch (_) {
      await _storage.delete(key: _key);
      return false;
    }
  }
}
