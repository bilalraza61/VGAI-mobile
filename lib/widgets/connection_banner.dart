import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/providers.dart';

/// Shown when the live feed cannot reach the backend.
class ConnectionBanner extends ConsumerWidget {
  const ConnectionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final error = live.value?.error ?? (live.hasError ? '${live.error}' : null);
    if (error == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final server = ref.watch(serverUrlProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: scheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(Icons.wifi_off, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Cannot reach the server',
                    style: TextStyle(
                        color: scheme.onErrorContainer, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('$server — retrying. Is the phone on the same Wi-Fi as the PC?',
                    style: TextStyle(color: scheme.onErrorContainer, fontSize: 12)),
              ]),
            ),
            TextButton(
              onPressed: () => context.go('/settings'),
              child: Text('Change', style: TextStyle(color: scheme.onErrorContainer)),
            ),
          ]),
        ),
      ),
    );
  }
}
