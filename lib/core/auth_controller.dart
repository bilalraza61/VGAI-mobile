import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'push_service.dart';

/// Supabase session plus the user's row from the `profiles` table
/// (shared with the web dashboard).
class AuthController extends ChangeNotifier {
  AuthController() {
    _session = _auth.currentSession;
    _sub = _auth.onAuthStateChange.listen((data) {
      final hadUser = _session?.user.id;
      _session = data.session;
      if (_session == null) {
        _profile = null;
        _profileError = null;
        notifyListeners();
      } else if (_session!.user.id != hadUser || _profile == null) {
        loadProfile();
      }
    });
    if (_session != null) loadProfile();
  }

  final GoTrueClient _auth = Supabase.instance.client.auth;
  late final StreamSubscription<AuthState> _sub;

  Session? _session;
  UserProfile? _profile;
  String? _profileError;
  bool _loadingProfile = false;

  bool get isSignedIn => _session != null;
  UserProfile? get profile => _profile;
  String? get profileError => _profileError;

  /// Signed in but the profile is still being fetched.
  bool get isResolving => isSignedIn && _profile == null && _profileError == null;

  String get displayName => _profile?.name ?? _session?.user.email ?? 'Operator';

  Future<void> loadProfile() async {
    final user = _session?.user;
    if (user == null || _loadingProfile) return;
    _loadingProfile = true;
    _profileError = null;
    notifyListeners();
    try {
      final row = await Supabase.instance.client
          .from('profiles')
          .select('id, email, name, role, status')
          .eq('id', user.id)
          .maybeSingle();
      if (row == null) {
        _profileError = 'No profile found for this account.';
      } else {
        _profile = UserProfile.fromJson(row);
        if (_profile!.isActive) {
          unawaited(PushService.instance.onSignedIn());
        }
      }
    } catch (e) {
      _profileError = 'Could not load your profile: $e';
    } finally {
      _loadingProfile = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) =>
      _auth.signInWithPassword(email: email.trim(), password: password);

  /// New accounts are always `viewer` and `inactive` until an admin approves them
  /// in the web dashboard (the database trigger enforces the status).
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await _auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim(), 'role': 'viewer', 'status': 'inactive'},
    );
    // With email-enumeration protection on, an existing email returns a user
    // with no identities instead of an error.
    final identities = res.user?.identities;
    if (identities != null && identities.isEmpty) {
      throw const AuthException('An account with this email already exists.');
    }
  }

  Future<void> resetPassword(String email) => _auth.resetPasswordForEmail(email.trim());

  Future<void> signOut() async {
    await PushService.instance.onSignedOut();
    await _auth.signOut();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final authProvider = ChangeNotifierProvider<AuthController>((ref) => AuthController());
