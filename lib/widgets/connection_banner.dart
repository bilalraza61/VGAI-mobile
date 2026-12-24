import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/providers.dart';
import '../core/server_address.dart';
import '../core/ui.dart';

/// True when the live feed cannot reach the backend right now.
bool isOffline(WidgetRef ref) {
  final live = ref.watch(liveProvider);
  return live.value?.error != null || live.hasError;
}

/// Slim strip shown above content when the backend stops answering but the
/// screen still has the last data it received.
class ConnectionBanner extends ConsumerWidget {
  const ConnectionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isOffline(ref)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        decoration: BoxDecoration(
          color: VG.amber.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(VG.radius),
          border: Border.all(color: VG.amber.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: VG.amber)),
            const SizedBox(width: 12),
            const Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Offline',
                      style: TextStyle(color: VG.amber, fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text: ' · showing last data, reconnecting…',
                      style: TextStyle(color: VG.sidebarForeground),
                    ),
                  ],
                ),
                style: TextStyle(fontSize: 13),
              ),
            ),
            TextButton(onPressed: () => context.go('/settings'), child: const Text('Settings')),
          ],
        ),
      ),
    );
  }
}

/// Full-area state for when the backend can't be reached and there is
/// nothing to show yet.
class OfflineView extends ConsumerWidget {
  const OfflineView({super.key, this.onRetry, this.compact = false});

  /// Extra work for "Try again" besides reconnecting the live feed.
  final VoidCallback? onRetry;

  /// Less top spacing, for use inside a list under a header.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final server = ref.watch(serverUrlProvider);
    // A release build pointed at an http:// address: retrying won't help.
    final insecure = !isAllowedServerUrl(server);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(28, compact ? 28 : 48, 28, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: VG.card,
                  border: Border.all(color: VG.secondary),
                  boxShadow: [BoxShadow(color: VG.amber.withValues(alpha: 0.10), blurRadius: 28)],
                ),
                child: Icon(insecure ? Icons.lock_outline : Icons.cloud_off_rounded, size: 34, color: VG.amber),
              ),
              const SizedBox(height: 20),
              Text(
                insecure ? 'Secure connection needed' : "Can't reach VisionGuard",
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                insecure
                    ? 'This app connects to the server only over HTTPS. Change the server address '
                          'so it starts with https://.'
                    : allowPlainHttp
                    ? 'The VisionGuard server isn\'t responding. Check that it\'s running on the PC '
                          'and that this phone is on the same Wi-Fi.'
                    : 'The VisionGuard server isn\'t responding. Check your internet connection '
                          'and the server address.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: VG.mutedForeground, height: 1.45),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: VG.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: VG.secondary),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.dns_outlined, size: 16, color: VG.mutedForeground),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        server,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: VG.sidebarForeground),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (insecure)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => context.go('/settings'),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('Server settings'),
                  ),
                )
              else ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      ref.invalidate(liveProvider);
                      onRetry?.call();
                    },
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Try again'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => context.go('/settings'),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('Server settings'),
                  ),
                ),
              ],
              if (!insecure) ...[const SizedBox(height: 18), _reconnecting],
            ],
          ),
        ),
      ),
    );
  }

  static const _reconnecting = Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6, color: VG.mutedForeground)),
      SizedBox(width: 8),
      Flexible(
        child: Text('Reconnecting automatically…', style: TextStyle(fontSize: 12.5, color: VG.mutedForeground)),
      ),
    ],
  );
}
