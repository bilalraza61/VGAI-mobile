import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'network.dart';
import 'push_service.dart';

/// Shown while the account can't be checked because Supabase is unreachable.
const accountCheckOfflineMessage =
    'VisionGuard needs the internet to confirm your account. Check that the phone is online. '
    'It keeps trying by itself.';

/// How long to wait before the next automatic account check while offline:
/// 5 s, 10 s, 20 s, then every 30 s.
@visibleForTesting
Duration profileRetryDelay(int attempt) => Duration(seconds: min(30, 5 << min(attempt, 3)));

/// Supabase session plus the user's row from the `profiles` table
/// (shared with the web dashboard).
class AuthController extends ChangeNotifier {
  AuthController() {
    _session = _auth.currentSession;
    _sub = _auth.onAuthStateChange.listen(
      (data) {
        final hadUser = _session?.user.id;
        _session = data.session;
        if (_session == null) {
          _retry?.cancel();
          _retries = 0;
          _offline = false;
          _profile = null;
          _profileError = null;
          notifyListeners();
        } else if (_session!.user.id != hadUser || _profile == null) {
          loadProfile();
        }
      },
      // A background token refresh that failed, for example while offline.
      // Supabase keeps the session and tries again by itself.
      onError: (Object e) => debugPrint('[Auth] $e'),
    );
    if (_session != null) loadProfile();
  }

  final GoTrueClient _auth = Supabase.instance.client.auth;
  late final StreamSubscription<AuthState> _sub;

  Session? _session;
  UserProfile? _profile;
  String? _profileError;
  bool _loadingProfile = false;
  bool _offline = false;
  Timer? _retry;
  int _retries = 0;

  bool get isSignedIn => _session != null;
  UserProfile? get profile => _profile;
  String? get profileError => _profileError;

  /// Signed in but the profile is still being fetched.
  bool get isResolving => isSignedIn && _profile == null && _profileError == null;

  /// The last account check couldn't reach Supabase. It's tried again
  /// automatically until it gets through.
  bool get isOffline => _offline;

  /// An account check is running.
  bool get isCheckingProfile => _loadingProfile;

  String get displayName => _profile?.name ?? _session?.user.email ?? 'Operator';

  Future<void> loadProfile() async {
    final user = _session?.user;
    if (user == null || _loadingProfile) return;
    _retry?.cancel();
    _loadingProfile = true;
    // While offline, the offline notice stays up during the next attempt, so
    // the screen doesn't flip back to the loading spinner every time.
    if (!_offline) _profileError = null;
    notifyListeners();
    try {
      final row = await Supabase.instance.client
          .from('profiles')
          .select('id, email, name, role, status')
          .eq('id', user.id)
          .maybeSingle()
          // One attempt: when it fails, the retry below takes over, quietly.
          .retry(enabled: false);
      _offline = false;
      _retries = 0;
      if (row == null) {
        _profileError = 'No profile found for this account.';
      } else {
        _profileError = null;
        _profile = UserProfile.fromJson(row);
        if (_profile!.isActive) {
          unawaited(PushService.instance.onSignedIn());
        }
      }
    } catch (e) {
      if (isNetworkError(e)) {
        _offline = true;
        _profileError = accountCheckOfflineMessage;
        _retry = Timer(profileRetryDelay(_retries++), loadProfile);
      } else {
        _offline = false;
        _profileError = 'Could not load your profile: $e';
      }
    } finally {
      _loadingProfile = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) =>
      _auth.signInWithPassword(email: email.trim(), password: password);

  /// New accounts are always `viewer` and `inactive` until an admin approves them
  /// in the web dashboard (the database trigger enforces the status).
  Future<void> register({required String name, required String email, required String password}) async {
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

  /// Permanently deletes the signed-in user's account (Google Play requires an
  /// in-app way to do this). Needs the `delete_own_account` function in
  /// Supabase (docs/supabase/delete_own_account.sql). The password is checked
  /// first, so nobody holding an unlocked phone can delete the account.
  Future<void> deleteAccount(String password) async {
    final email = _session?.user.email;
    if (email == null) throw const AuthException('You are not signed in.');
    await _auth.signInWithPassword(email: email, password: password);
    // Take this phone off the push list while the account still exists.
    await PushService.instance.onSignedOut();
    try {
      await Supabase.instance.client.rpc('delete_own_account');
    } catch (_) {
      // Still signed in, so turn push back on for this phone.
      if (_profile?.isActive ?? false) unawaited(PushService.instance.onSignedIn());
      rethrow;
    }
    // The account is gone on the server. signOut clears the phone's session
    // before it calls the server, so a failed call there doesn't matter.
    try {
      await _auth.signOut();
    } catch (_) {}
  }

  Future<void> signOut() async {
    // Offline, the push clean-up can take a while: it carries on in the
    // background instead of holding up signing out.
    await PushService.instance.onSignedOut().timeout(const Duration(seconds: 10), onTimeout: () {});
    try {
      await _auth.signOut();
    } catch (e) {
      // The phone's session is cleared before the server is told, so offline
      // the user is still signed out here; only the server isn't told.
      if (!isNetworkError(e)) rethrow;
    }
  }

  @override
  void dispose() {
    _retry?.cancel();
    _sub.cancel();
    super.dispose();
  }
}

final authProvider = ChangeNotifierProvider<AuthController>((ref) => AuthController());
