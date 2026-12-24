import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/env.dart';
import 'core/network.dart';
import 'core/providers.dart';
import 'core/push_service.dart';
import 'core/secure_session_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep the app's debug messages out of the phone's log in release builds:
  // anyone with USB debugging access can read it.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};

  // Draw behind the system bars so the navy app shows through them, instead of
  // Android's default light-grey navigation bar.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  if (!Env.hasSupabase) {
    runApp(const _MissingConfigApp());
    return;
  }

  final prefs = await SharedPreferences.getInstance();
  await SecureSessionStorage.isHealthy();
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseKey,
    // Session tokens live in the Android Keystore / iOS Keychain.
    authOptions: const FlutterAuthClientOptions(localStorage: SecureSessionStorage()),
    // Sign-in and account checks give up after 15 s instead of spinning for
    // minutes when the phone's network has no internet.
    httpClient: TimeLimitedClient(),
  );
  await PushService.instance.init(prefs);

  runApp(ProviderScope(overrides: [prefsProvider.overrideWithValue(prefs)], child: const VisionGuardApp()));
}

/// Shown when the app was started without `--dart-define-from-file=env.json`.
class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true),
    home: const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Supabase is not configured.\n\n'
            'Copy env.example.json to env.json, fill it in, and run:\n'
            'flutter run --dart-define-from-file=env.json',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
