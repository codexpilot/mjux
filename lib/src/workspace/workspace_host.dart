import 'package:material_ui/material_ui.dart';
import 'package:jcore/jux.dart'
    show PanelActionBarConfig, SessionContext, ActionContext, DimensionSet;

import 'workspace_layout_defaults.dart';
import 'workspace_layout_preferences.dart';

/// An action for the active Surface in the FAB bottom sheet.
class WorkspaceAction {
  const WorkspaceAction({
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

/// Host callbacks and permissions for a shared record workspace.
///
/// Provides all callbacks and configuration needed by the MJUX shell.
class WorkspaceHost {
  const WorkspaceHost({
    required this.session,
    required this.onRequestSignOut,
    required this.onRequestChangePassword,
    this.onBack,
    this.actionOptions,
    this.applicationTitle,
    this.notificationsBuilder,
    this.onChangeDomain,
    required this.authorizedDestinationIds,
    this.destinationPermissions = const {},
    this.enabledGlobalActions = const [],
    this.hasDraft,
    this.confirmDiscardChanges,
    this.loadLayoutDefaults,
    this.layoutPreferences,
    this.preferenceController,
    this.onWorkspaceSettings,
    this.dimensionSets = const {},
  });

  /// Session context (user ID, channel ID, token).
  final SessionContext session;

  /// Called when user requests sign out from the Account section of the right drawer.
  /// Receives a callback that returns true if there are unsaved changes.
  final Future<void> Function(bool Function() hasDraft) onRequestSignOut;

  /// Called when user requests a password change in the right drawer.
  final VoidCallback onRequestChangePassword;

  /// Called when back navigation should delegate to parent (optional).
  final VoidCallback? onBack;
  final PanelActionBarConfig? Function(String panelKey)? actionOptions;
  final VoidCallback? onChangeDomain;
  final String? applicationTitle;

  /// Builds the signed-in window's notification content inside the right drawer.
  final WidgetBuilder? notificationsBuilder;

  /// List of authorized destination IDs for this user.
  final Set<String> authorizedDestinationIds;

  /// Permissions per destination (optional, for future use).
  final Map<String, Set<String>> destinationPermissions;

  /// Actions available for the active Surface in the FAB bottom sheet.
  final List<WorkspaceAction> enabledGlobalActions;

  /// Returns true if any workspace has unsaved changes.
  final bool Function()? hasDraft;

  /// Shows confirmation dialog and returns true if navigation should proceed.
  final Future<bool> Function(BuildContext context)? confirmDiscardChanges;

  /// Loads server-provided workspace defaults; failures use built-in defaults.
  final WorkspaceLayoutDefaultsLoader? loadLayoutDefaults;

  /// Version 1 personal choices already scoped to this workspace and user.
  final Map<String, Object?>? layoutPreferences;

  /// The host owns the preferences for this session and definition.
  final WorkspaceLayoutPreferences? preferenceController;

  /// Opens the host's full workspace configuration page when enabled.
  final Future<void> Function()? onWorkspaceSettings;

  /// Dimension sets for dimensional TypeX selectors (fieldType, columnType, etc.).
  final Map<String, DimensionSet> dimensionSets;
}
