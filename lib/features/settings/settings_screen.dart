import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/appearance.dart';
import '../../core/auth_controller.dart';
import '../../core/providers.dart';
import '../../core/push_service.dart';
import '../../core/server_address.dart';
import '../../core/ui.dart';
import '../auth/delete_account.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _testing = false;

  Future<void> _editServer() async {
    final controller = TextEditingController(text: ref.read(serverUrlProvider));
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> save() async {
            try {
              await ref.read(serverUrlProvider.notifier).set(controller.text);
              if (ctx.mounted) Navigator.pop(ctx, true);
            } on FormatException catch (e) {
              setDialogState(() => error = e.message);
            }
          }

          return AlertDialog(
            title: const Text('Server address'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  allowPlainHttp
                      ? 'Your PC\'s Wi-Fi IP and the backend port, for example '
                            'http://192.168.1.10:8000. Run "ipconfig" on the PC to find the IPv4 address.'
                      : 'The web address of your VisionGuard server, for example '
                            'https://vision.example.com. Your administrator can tell you what it is.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  autofocus: true,
                  onSubmitted: (_) => save(),
                  decoration: InputDecoration(hintText: exampleServerUrl, errorText: error, errorMaxLines: 3),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: save, child: const Text('Save')),
            ],
          );
        },
      ),
    );
    if (saved == true) {
      await PushService.instance.onServerChanged();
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
    final appearance = ref.watch(appearanceProvider);
    final push = PushService.instance;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Panel(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [VG.primary.withValues(alpha: 0.5), VG.accent],
                        ),
                      ),
                      child: Text(
                        auth.displayName.isEmpty ? '?' : auth.displayName[0].toUpperCase(),
                        style: VGText.section.copyWith(fontSize: 23),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(auth.displayName, style: VGText.section),
                          const SizedBox(height: 2),
                          Text(profile?.email ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: VGText.meta),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pill(titleCase(profile?.role ?? ''), color: theme.colorScheme.primary),
                  ],
                ),
              ),
            ],
          ),
          if (profile?.isAdmin ?? false) ...[
            const SizedBox(height: 20),
            _label(context, 'Administration'),
            Panel(
              children: [
                ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: const Text('Manage users'),
                  subtitle: const Text('Approve sign-ups, set roles'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/users'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          _label(context, 'Connection'),
          Panel(
            children: [
              ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: const Text('Server address'),
                subtitle: Text(server),
                trailing: const Icon(Icons.edit_outlined),
                onTap: _editServer,
              ),
              ListTile(
                leading: const Icon(Icons.network_check),
                title: const Text('Test connection'),
                trailing: _testing
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : null,
                onTap: _testing ? null : _test,
              ),
            ],
          ),
          const SizedBox(height: 20),
          _label(context, 'Notifications'),
          Panel(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.notifications_active_outlined),
                title: const Text('Push alerts on this phone'),
                subtitle: StreamBuilder<void>(
                  stream: push.changes,
                  builder: (_, _) => Text(switch (push.state) {
                    PushState.on => 'On. Incidents arrive even when the app is closed.',
                    PushState.off => 'Off for this phone.',
                    PushState.blocked =>
                      'Notifications are blocked. Allow them for VisionGuard in your phone settings.',
                    PushState.waiting => 'Connecting this phone to the server…',
                    PushState.notConfigured => 'Not set up in this version of the app.',
                  }),
                ),
                value: push.isAvailable && push.isEnabled,
                onChanged: push.isAvailable
                    ? (v) async {
                        await push.setEnabled(v);
                        setState(() {});
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 20),
          _label(context, 'Appearance'),
          Panel(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<Appearance>(
                      segments: [
                        for (final a in Appearance.values)
                          ButtonSegment(value: a, icon: Icon(a.icon, size: 18), label: Text(a.label)),
                      ],
                      selected: {appearance},
                      showSelectedIcon: false,
                      onSelectionChanged: (picked) => ref.read(appearanceProvider.notifier).set(picked.single),
                    ),
                    const SizedBox(height: 10),
                    Text("Auto follows your phone's dark mode setting.", style: VGText.meta),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _label(context, 'About'),
          Panel(
            children: [
              const ListTile(
                leading: Icon(Icons.shield_outlined),
                title: Text('VisionGuard AI mobile'),
                subtitle: Text('Fire, weapon and fall detection alerts'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _label(context, 'Account'),
          Panel(
            children: [
              ListTile(
                leading: Icon(Icons.person_remove_outlined, color: theme.colorScheme.error),
                title: Text('Delete account', style: TextStyle(color: theme.colorScheme.error)),
                subtitle: const Text('Permanently remove your account from VisionGuard'),
                onTap: () => confirmDeleteAccount(context),
              ),
            ],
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
    padding: const EdgeInsets.only(left: 4, bottom: 10),
    child: Text(text, style: VGText.section.copyWith(fontSize: 16, color: VG.sidebarForeground)),
  );
}
