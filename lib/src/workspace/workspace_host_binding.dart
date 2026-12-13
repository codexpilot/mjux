import 'package:material_ui/material_ui.dart';
import 'package:jcore/jux.dart' show SessionContext, ActionContext;

export 'package:jcore/jux.dart' show SessionContext, ActionContext;

/// Global action definition for FAB menu.
class GlobalAction {
  const GlobalAction({
    required this.actionId,
    required this.label,
    required this.icon,
    required this.onExecute,
    this.isEnabled,
  });

  final String actionId;
  final String label;
  final IconData icon;
  final Future<void> Function(BuildContext context, ActionContext) onExecute;
  final bool Function(ActionContext)? isEnabled;
}

/// Host binding for Dataset native workspace integration.
///
/// Provides all callbacks and configuration needed by the MJUX shell.
class WorkspaceHostBinding {
  const WorkspaceHostBinding({
    required this.session,
    required this.onRequestSignOut,
    required this.onRequestChangePassword,
    this.onBack,
    required this.authorizedDestinationIds,
    this.destinationPermissions = const {},
    this.enabledGlobalActions = const [],
    this.hasDraft,
    this.confirmDiscardChanges,
  });

  /// Session context (user ID, channel ID, token).
  final SessionContext session;

  /// Called when user requests sign out from account menu.
  /// Receives a callback that returns true if there are unsaved changes.
  final Future<void> Function(bool Function() hasDraft) onRequestSignOut;

  /// Called when user requests password change from account menu.
  final VoidCallback onRequestChangePassword;

  /// Called when back navigation should delegate to parent (optional).
  final VoidCallback? onBack;

  /// List of authorized destination IDs for this user.
  final Set<String> authorizedDestinationIds;

  /// Permissions per destination (optional, for future use).
  final Map<String, Set<String>> destinationPermissions;

  /// Global actions available in the FAB menu.
  final List<GlobalAction> enabledGlobalActions;

  /// Returns true if any workspace has unsaved changes.
  final bool Function()? hasDraft;

  /// Shows confirmation dialog and returns true if navigation should proceed.
  final Future<bool> Function(BuildContext context)? confirmDiscardChanges;
}
