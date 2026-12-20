import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../localization/jux_localization_scope.dart';

import 'package:jcore/jux.dart' show UxTargetPath;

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
      setState(() => _error = 'password.errorEnterCurrent');
      return;
    }
    if (password.runes.length < 8 || utf8.encode(password).length > 72) {
      setState(() => _error = 'password.errorLength');
      return;
    }
    if (password != _confirm.text) {
      setState(() => _error = 'password.errorMismatch');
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
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'password.errorFailed');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titleMsg = resolveSharedMessage(
      context,
      'password.title',
      fallback: 'Change password',
    );
    final currentLabel = resolveSharedMessage(
      context,
      'password.currentLabel',
      fallback: 'Current password',
    );
    final newLabel = resolveSharedMessage(
      context,
      'password.newLabel',
      fallback: 'New password',
    );
    final confirmLabel = resolveSharedMessage(
      context,
      'password.confirmLabel',
      fallback: 'Confirm new password',
    );
    final cancelMsg = resolveSharedMessage(
      context,
      'command.cancel',
      fallback: 'Cancel',
    );
    final savingMsg = resolveSharedMessage(
      context,
      'password.saving',
      fallback: 'Saving…',
    );
    final changeMsg = resolveSharedMessage(
      context,
      'password.change',
      fallback: 'Change password',
    );

    final root = UxTargetPath.build([
      JuxLocalizationScope.of(context).appKey,
      'password',
    ]);
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(titleMsg),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UxNativeControl(
                target: root.append(['current']),
                child: TextField(
                  controller: _current,
                  obscureText: true,
                  enabled: !_saving,
                  decoration: InputDecoration(labelText: currentLabel),
                ),
              ),
              UxNativeControl(
                target: root.append(['next']),
                child: TextField(
                  controller: _next,
                  obscureText: true,
                  enabled: !_saving,
                  decoration: InputDecoration(labelText: newLabel),
                ),
              ),
              UxNativeControl(
                target: root.append(['confirm']),
                child: TextField(
                  controller: _confirm,
                  obscureText: true,
                  enabled: !_saving,
                  decoration: InputDecoration(labelText: confirmLabel),
                ),
              ),
              if (_error != null)
                Text(
                  resolveSharedMessage(context, _error!),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            child: Text(cancelMsg),
          ),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: Text(_saving ? savingMsg : changeMsg),
          ),
        ],
      ),
    );
  }
}
