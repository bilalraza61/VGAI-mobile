import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/appearance.dart';
import 'core/auth_controller.dart';
import 'core/providers.dart';
import 'core/push_service.dart';
import 'core/ui.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/analytics/analytics_screen.dart';
import 'features/auth/auth_screens.dart';
import 'features/cameras/cameras_screen.dart';
import 'features/cameras/live_camera_screen.dart';
import 'features/home/home_screen.dart';
import 'features/incidents/incident_detail_screen.dart';
import 'features/incidents/incidents_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/users/users_screen.dart';
import 'models/models.dart';

final _rootKey = GlobalKey<NavigatorState>();
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

const _publicRoutes = {'/login', '/register', '/forgot-password'};

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.read(authProvider);
  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/home',
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (!auth.isSignedIn) return _publicRoutes.contains(loc) ? null : '/login';
      if (auth.isResolving) return loc == '/splash' ? null : '/splash';
      if (auth.profile == null || !auth.profile!.isActive) {
        return loc == '/pending' ? null : '/pending';
      }
      if (_publicRoutes.contains(loc) || loc == '/splash' || loc == '/pending') return '/home';
      if (loc == '/users' && !auth.profile!.isAdmin) return '/settings';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordScreen()),
      GoRoute(path: '/pending', builder: (_, _) => const PendingApprovalScreen()),
      GoRoute(
        path: '/incident/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => _BottomSafe(IncidentDetailScreen(id: s.pathParameters['id']!)),
      ),
      GoRoute(path: '/users', parentNavigatorKey: _rootKey, builder: (_, _) => const _BottomSafe(UsersScreen())),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const _BottomSafe(NotificationsScreen()),
      ),
      GoRoute(
        path: '/camera/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => _BottomSafe(LiveCameraScreen(cameraId: s.pathParameters['id']!)),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _Shell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/incidents',
                builder: (_, s) => IncidentsScreen(initialStatus: s.uri.queryParameters['status']),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/cameras', builder: (_, _) => const CamerasScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/analytics', builder: (_, _) => const AnalyticsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen())],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class VisionGuardApp extends ConsumerStatefulWidget {
  const VisionGuardApp({super.key});
  @override
  ConsumerState<VisionGuardApp> createState() => _VisionGuardAppState();
}

class _VisionGuardAppState extends ConsumerState<VisionGuardApp> with WidgetsBindingObserver {
  StreamSubscription<String>? _pushTaps;

  VGPalette get _wantedPalette =>
      ref.read(appearanceProvider).paletteFor(WidgetsBinding.instance.platformDispatcher.platformBrightness);

  /// Switches the colours for Settings → Appearance, or when "Auto" follows
  /// the phone into or out of dark mode.
  void _applyAppearance() {
    final palette = _wantedPalette;
    if (identical(palette, VG.palette) || !mounted) return;
    VG.usePalette(palette);
    refreshForPalette(context as Element);
    setState(() {});
  }

  @override
  void didChangePlatformBrightness() => _applyAppearance();

  @override
  void initState() {
    super.initState();
    VG.usePalette(_wantedPalette);
    WidgetsBinding.instance.addObserver(this);
    // Open the incident from a tapped notification.
    // Push registration talks to whichever server is set in Settings.
    PushService.instance.attachApi(() => ref.read(apiProvider));
    final router = ref.read(routerProvider);
    _pushTaps = PushService.instance.openedEvents.listen((id) => router.push('/incident/$id'));
    final initial = PushService.instance.takeInitialEventId();
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => router.push('/incident/$initial'));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pushTaps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appearanceProvider, (_, _) => _applyAppearance());
    final light = VG.isLight;
    return MaterialApp.router(
      title: 'VisionGuard',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Switch in one step: screens read VG colours directly and don't animate.
      themeAnimationDuration: Duration.zero,
      scaffoldMessengerKey: scaffoldMessengerKey,
      routerConfig: ref.watch(routerProvider),
      // Status and navigation bar icons dark on the light look, light on the dark one.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: light ? Brightness.dark : Brightness.light,
          statusBarBrightness: light ? Brightness.light : Brightness.dark,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness: light ? Brightness.dark : Brightness.light,
          systemNavigationBarContrastEnforced: false,
        ),
        child: child!,
      ),
    );
  }
}

/// Keeps full-screen pages clear of Android's navigation bar now that the app
/// draws edge to edge (tab pages get this from the bottom NavigationBar).
class _BottomSafe extends StatelessWidget {
  const _BottomSafe(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: VG.background,
    child: SafeArea(top: false, left: false, right: false, child: child),
  );
}

/// Bottom navigation, the open-alerts badge, and in-app banners for new incidents.
class _Shell extends ConsumerWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps the live feed connected while the user is signed in.
    final live = ref.watch(liveProvider);
    final active = live.value?.snapshot?.activeEvents.total ?? 0;

    ref.listen(liveProvider, (prev, next) {
      final before = prev?.value?.snapshot?.recentEvents;
      final after = next.value?.snapshot?.recentEvents;
      if (before == null || after == null || after.total <= before.total) return;
      final newest = after.events.isEmpty ? null : after.events.first;
      if (newest != null) _announce(ref, newest);
    });

    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: VG.barBorder, width: 1.5)),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.shield_outlined),
              selectedIcon: Icon(Icons.shield),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Badge(isLabelVisible: active > 0, label: Text('$active'), child: const Icon(Icons.warning_amber)),
              selectedIcon: Badge(isLabelVisible: active > 0, label: Text('$active'), child: const Icon(Icons.warning)),
              label: 'Incidents',
            ),
            const NavigationDestination(
              icon: Icon(Icons.videocam_outlined),
              selectedIcon: Icon(Icons.videocam),
              label: 'Cameras',
            ),
            const NavigationDestination(
              icon: Icon(Icons.bar_chart_rounded),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Analytics',
            ),
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }

  void _announce(WidgetRef ref, Incident e) {
    final messenger = scaffoldMessengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: severityColor(e.severity),
          duration: const Duration(seconds: 8),
          content: Row(
            children: [
              EventIcon(e.eventType, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${titleCase(e.severity)} alert: ${eventLabel(e.eventType).toLowerCase()} on ${e.cameraId}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'View',
            textColor: Colors.white,
            onPressed: () => ref.read(routerProvider).push('/incident/${e.id}'),
          ),
        ),
      );
  }
}
