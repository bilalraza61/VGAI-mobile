import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/auth_controller.dart';
import '../../core/ui.dart';
import '../../models/models.dart';

/// Roles in order of access, with the dashboard's descriptions.
const userRoles = <String, String>{
  'admin': 'Full access, user management and settings',
  'manager': 'Handle incidents, control cameras, analytics',
  'officer': 'Live feeds, respond to incidents, add notes',
  'viewer': 'Read-only access to feeds and incidents',
};

Color roleColor(String role) => switch (role) {
  'admin' => VG.red,
  'manager' => VG.primary,
  'officer' => VG.blue,
  _ => VG.mutedForeground,
};

/// All rows of the shared `profiles` table. Who may read and change them is
/// enforced by Supabase (row-level security and the trigger in
/// migrations/003_secure_profiles.sql), not by this screen.
final usersProvider = FutureProvider.autoDispose<List<UserProfile>>((ref) async {
  final client = Supabase.instance.client;
  // Refresh when any profile changes, including sign-ups and edits from the dashboard.
  final channel = client
      .channel('profiles-mobile')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'profiles',
        callback: (_) => ref.invalidateSelf(),
      )
      .subscribe();
  ref.onDispose(() => client.removeChannel(channel));

  final rows = await client.from('profiles').select('id, email, name, role, status').order('name');
  return rows.map(UserProfile.fromJson).toList();
});

/// Saves a profile and checks the database really changed it: a row blocked by
/// row-level security comes back empty rather than as an error.
Future<void> saveUser(String id, {required String name, required String role, required String status}) async {
  final rows = await Supabase.instance.client
      .from('profiles')
      .update({'name': name, 'role': role, 'status': status})
      .eq('id', id)
      .select('id');
  if (rows.isEmpty) {
    throw const PostgrestException(message: 'Not allowed: only active admins can change users.');
  }
}

String describeSaveError(Object e) => e is PostgrestException ? e.message : '$e';

enum UserFilter { all, pending, active }

/// Pending approval first, then by name.
List<UserProfile> filterUsers(List<UserProfile> users, UserFilter filter, String query) {
  final q = query.trim().toLowerCase();
  final list =
      users.where((u) {
        final matches = q.isEmpty || u.name.toLowerCase().contains(q) || u.email.toLowerCase().contains(q);
        final inFilter = switch (filter) {
          UserFilter.all => true,
          UserFilter.pending => !u.isActive,
          UserFilter.active => u.isActive,
        };
        return matches && inFilter;
      }).toList()..sort((a, b) {
        if (a.isActive != b.isActive) return a.isActive ? 1 : -1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  return list;
}

class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});
  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  UserFilter _filter = UserFilter.all;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(usersProvider);
    final me = ref.watch(authProvider).profile;
    final all = users.value ?? const <UserProfile>[];
    final pending = all.where((u) => !u.isActive).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Users')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(usersProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name or email'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in UserFilter.values)
                  ChoiceChip(
                    label: Text(switch (f) {
                      UserFilter.all => 'All ${all.length}',
                      UserFilter.pending => 'Waiting $pending',
                      UserFilter.active => 'Active ${all.length - pending}',
                    }),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ...users.when(
              loading: () => const [
                Padding(
                  padding: EdgeInsets.only(top: 100),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, _) => [
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: MessageView(
                    icon: Icons.error_outline,
                    title: 'Could not load users',
                    message: describeSaveError(e),
                  ),
                ),
              ],
              data: (list) {
                final shown = filterUsers(list, _filter, _query);
                if (shown.isEmpty) {
                  return [
                    const Padding(
                      padding: EdgeInsets.only(top: 60),
                      child: MessageView(icon: Icons.group_outlined, title: 'No users match'),
                    ),
                  ];
                }
                return [
                  Panel(
                    dividerIndent: 72,
                    children: [for (final u in shown) _UserTile(user: u, isMe: u.id == me?.id)],
                  ),
                ];
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _UserTile extends ConsumerStatefulWidget {
  const _UserTile({required this.user, required this.isMe});
  final UserProfile user;
  final bool isMe;
  @override
  ConsumerState<_UserTile> createState() => _UserTileState();
}

class _UserTileState extends ConsumerState<_UserTile> {
  bool _approving = false;

  Future<void> _approve() async {
    final u = widget.user;
    setState(() => _approving = true);
    try {
      await saveUser(u.id, name: u.name, role: u.role, status: 'active');
      ref.invalidate(usersProvider);
      if (mounted) showSnack(context, '${u.name} approved as ${u.role}');
    } catch (e) {
      if (mounted) showSnack(context, describeSaveError(e), error: true);
    } finally {
      if (mounted) setState(() => _approving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => showModalBottomSheet<void>(
          useSafeArea: true,
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _EditUserSheet(user: u, isMe: widget.isMe),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: roleColor(u.role).withValues(alpha: 0.18),
                child: Text(
                  u.name.isEmpty ? '?' : u.name[0].toUpperCase(),
                  style: TextStyle(color: roleColor(u.role), fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isMe ? '${u.name} (you)' : u.name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      u.email,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        Pill(titleCase(u.role), color: roleColor(u.role)),
                        Pill(
                          u.isActive ? 'Active' : 'Waiting for approval',
                          color: u.isActive ? VG.green : VG.amber,
                          icon: Icons.circle,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!u.isActive && !widget.isMe)
                _approving
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                    : FilledButton(
                        onPressed: _approve,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          backgroundColor: VG.green,
                        ),
                        child: const Text('Approve'),
                      )
              else
                const Icon(Icons.chevron_right, color: VG.mutedForeground),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditUserSheet extends ConsumerStatefulWidget {
  const _EditUserSheet({required this.user, required this.isMe});
  final UserProfile user;
  final bool isMe;
  @override
  ConsumerState<_EditUserSheet> createState() => _EditUserSheetState();
}

class _EditUserSheetState extends ConsumerState<_EditUserSheet> {
  late final _name = TextEditingController(text: widget.user.name);
  late String _role = widget.user.role;
  late bool _active = widget.user.isActive;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final u = widget.user;
    final name = _name.text.trim();
    if (name.isEmpty) {
      showSnack(context, 'Name cannot be empty', error: true);
      return;
    }
    final becomingAdmin = _role == 'admin' && u.role != 'admin';
    if (becomingAdmin) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Make admin?'),
          content: Text('$name will get full access, including managing users and settings.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Make admin')),
          ],
        ),
      );
      if (yes != true) return;
    }

    setState(() => _saving = true);
    try {
      await saveUser(u.id, name: name, role: _role, status: _active ? 'active' : 'inactive');
      ref.invalidate(usersProvider);
      if (widget.isMe) await ref.read(authProvider).loadProfile();
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Saved $name');
    } catch (e) {
      if (mounted) showSnack(context, describeSaveError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Admins can't change their own role or deactivate themselves, so nobody
    // locks themselves out from the phone.
    final locked = widget.isMe;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + sheetBottomInset(context)),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Edit user', style: VGText.title),
            Text(widget.user.email, style: theme.textTheme.bodySmall),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              subtitle: Text(_active ? 'Can sign in and use VisionGuard' : 'Blocked until approved'),
              value: _active,
              onChanged: locked ? null : (v) => setState(() => _active = v),
            ),
            const Divider(),
            const Text('Role', style: VGText.rowTitle),
            RadioGroup<String>(
              groupValue: _role,
              onChanged: (v) {
                if (!locked && v != null) setState(() => _role = v);
              },
              child: Column(
                children: [
                  for (final e in userRoles.entries)
                    RadioListTile<String>(
                      value: e.key,
                      enabled: !locked,
                      contentPadding: EdgeInsets.zero,
                      title: Text(titleCase(e.key)),
                      subtitle: Text(e.value),
                    ),
                ],
              ),
            ),
            if (locked)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'You can\'t change your own role or status. Ask another admin.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
