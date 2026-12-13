import 'dart:convert';

import 'package:material_ui/material_ui.dart';

/// Changes the current account password without discarding the workspace draft.
class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({required this.onSubmit, super.key});

  final Future<void> Function({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  })
  onSubmit;

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final password = _next.text;
    if (_current.text.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    if (password.runes.length < 8 || utf8.encode(password).length > 72) {
      setState(
        () => _error = 'Use at least 8 characters and at most 72 UTF-8 bytes.',
      );
      return;
    }
    if (password != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(
        currentPassword: _current.text,
        newPassword: password,
        confirmPassword: _confirm.text,
      );
      if (mounted) {
        setState(() => _saving = false);
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not change password. $error');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Change password'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _current,
              obscureText: true,
              enabled: !_saving,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            TextField(
              controller: _next,
              obscureText: true,
              enabled: !_saving,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
            TextField(
              controller: _confirm,
              obscureText: true,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
              ),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Saving…' : 'Change password'),
        ),
      ],
    ),
  );
}
