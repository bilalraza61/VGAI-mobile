import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/ui.dart';

/// Asks for the password, then permanently deletes the signed-in account.
/// Google Play requires apps with sign-up to offer this inside the app.
Future<void> confirmDeleteAccount(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _DeleteAccountDialog());

class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();
  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    // Both outlive this dialog: signing out moves the app to the sign-in screen.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await ref.read(authProvider).deleteAccount(_password.text);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _describe(e);
        });
      }
      return;
    }
    messenger.showSnackBar(
      const SnackBar(content: Text('Your account was deleted.'), behavior: SnackBarBehavior.floating),
    );
    if (mounted) navigator.pop();
  }

  static String _describe(Object e) {
    if (e is AuthException && (e.code == 'invalid_credentials' || e.message.contains('Invalid login'))) {
      return 'That password is not correct.';
    }
    if (e is PostgrestException && e.code == 'PGRST202') {
      return 'Account deletion is not set up on the server yet. Ask your VisionGuard administrator '
          'to delete your account.';
    }
    return describeError(e);
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('Delete your account?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This permanently deletes your VisionGuard account, including your name, email and '
                'sign-in, and stops alerts on this phone. You can\'t undo it.',
              ),
              const SizedBox(height: 10),
              const Text(
                'Notes and actions you added to incidents stay in your organization\'s incident records.',
                style: TextStyle(color: VG.mutedForeground),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _password,
                obscureText: true,
                autofocus: true,
                enabled: !_busy,
                onSubmitted: (_) => _delete(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  errorText: _error,
                  errorMaxLines: 4,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: _busy ? null : _delete,
            style: FilledButton.styleFrom(backgroundColor: error, foregroundColor: Colors.white),
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                : const Text('Delete account'),
          ),
        ],
      ),
    );
  }
}
