import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth_controller.dart';
import '../../core/env.dart';
import '../../core/providers.dart';
import '../../core/push_service.dart';
import '../../core/ui.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _testing = false;

  Future<void> _editServer() async {
    final controller = TextEditingController(text: ref.read(serverUrlProvider));
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server address'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Your PC\'s Wi-Fi IP and the backend port, for example '
              'http://192.168.1.10:8000. Run "ipconfig" on the PC to find the IPv4 address.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'http://192.168.1.10:8000'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Save')),
        ],
      ),
    );
    if (value != null && value.trim().isNotEmpty) {
      await ref.read(serverUrlProvider.notifier).set(value);
      await _test();
    }
  }

  Future<void> _test() async {
    setState(() => _testing = true);
    final ok = await ref.read(apiProvider).ping();
    if (!mounted) return;
    setState(() => _testing = false);
    showSnack(context, ok ? 'Connected to VisionGuard' : 'Server did not answer', error: !ok);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final profile = auth.profile;
    final server = ref.watch(serverUrlProvider);
    final push = PushService.instance;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: CircleAvatar(
                radius: 24,
                child: Text(auth.displayName.isEmpty ? '?' : auth.displayName[0].toUpperCase()),
              ),
              title: Text(auth.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(profile?.email ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Pill(titleCase(profile?.role ?? ''), color: theme.colorScheme.primary),
            ),
          ),
          if (profile?.isAdmin ?? false) ...[
            const SizedBox(height: 20),
            _label(context, 'Administration'),
            Card(
              child: ListTile(
                leading: const Icon(Icons.manage_accounts_outlined),
                title: const Text('Manage users'),
                subtitle: const Text('Approve sign-ups, set roles'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/users'),
              ),
            ),
          ],
          const SizedBox(height: 20),
          _label(context, 'Connection'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: const Text('Server address'),
                  subtitle: Text(server),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: _editServer,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.network_check),
                  title: const Text('Test connection'),
                  trailing: _testing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: _testing ? null : _test,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _label(context, 'Notifications'),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('Push alerts on this phone'),
              subtitle: Text(
                push.isAvailable
                    ? 'Incidents arrive even when the app is closed'
                    : 'Firebase is not configured in env.json',
              ),
              value: push.isAvailable && push.isEnabled,
              onChanged: push.isAvailable
                  ? (v) async {
                      await push.setEnabled(v);
                      setState(() {});
                    }
                  : null,
            ),
          ),
          const SizedBox(height: 20),
          _label(context, 'About'),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.shield_outlined),
                  title: Text('VisionGuard AI mobile'),
                  subtitle: Text('Fire, weapon and fall detection alerts'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.topic_outlined),
                  title: const Text('Alert topic'),
                  subtitle: Text(Env.pushTopic),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign out?'),
                  content: const Text('This phone will stop receiving push alerts.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
                  ],
                ),
              );
              if (yes == true) await auth.signOut();
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: theme.colorScheme.error,
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(letterSpacing: 1.2, color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}
