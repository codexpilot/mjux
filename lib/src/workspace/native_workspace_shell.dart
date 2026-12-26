/// Native workspace shell with universal two-button pattern.
///
/// Implements the three-layer z-index system:
/// - Layer 1000: Universal buttons (Navigation, Account)
/// - Layer 500: Panel floating buttons (optional, reserved)
/// - Layer 0: Workspace content (dock, panels)
library;

import 'dart:ui' as ui show DisplayFeature;

import 'package:material_ui/material_ui.dart';

import 'dock_geometry.dart';
import 'obstacle_geometry.dart';
import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import 'universal_button.dart';
import 'workspace_layout_defaults.dart';

/// Main application shell for native workspaces.
///
/// Places the visible menus and FAB at their measured target bounds.
///
/// The shell owns:
/// - Top-left: Navigation and dock settings (z-index 1000)
/// - Top-right: Account and notifications (z-index 1000)
/// - Global FAB: AI Chat, Export, and other actions (z-index 500)
///
/// The workspace provides:
/// - Dock and panel content (z-index 0)
/// - Surface bounds (usable area after dock/insets)
///
/// Usage:
/// ```dart
/// NativeWorkspaceShell(
///   workspace: workspaceContent,
///   surfaceBounds: Rect.fromLTWH(50, 48, 800, 600),
///   onNavigationPressed: () => openNavigationDrawer(),
///   onAccountPressed: () => openAccountMenu(),
///   onGlobalActionsPressed: () => openGlobalActions(),
/// )
/// ```
class NativeWorkspaceShell extends StatelessWidget {
  const NativeWorkspaceShell({
    super.key,
    required this.workspace,
    required this.surfaceBounds,
    required this.controlBounds,
    required this.safeInsets,
    required this.onNavigationPressed,
    this.onAccountPressed,
    required this.onGlobalActionsPressed,
    this.dockPlacement,
    this.accountButton,
    this.showFAB = true,
    this.useSafeArea = true,
    this.displayFeatures = const [],
    this.buttons,
    this.buttonSettings,
    this.keyboardInset = 0.0,
    this.fabBottomInset = 0.0,
  }) : assert(
         (accountButton == null) != (onAccountPressed == null),
         'Provide an account button or its callback.',
       );

  /// The complete workspace content (dock + panels).
  final Widget workspace;
  final Widget? accountButton;

  /// Usable surface area after dock, safe insets, keyboard, and hinge.
  ///
  /// Panels are always positioned within this rectangle.
  final Rect surfaceBounds;

  /// Resolved control boundary, or the window when computing standalone bounds.
  final Rect controlBounds;

  /// System safe area insets.
  final EdgeInsets safeInsets;

  /// Whether to constrain universal buttons to safe area.
  ///
  /// When true (default), buttons stay inside safe area.
  /// When false, buttons may use clear parts of the inset bands.
  final bool useSafeArea;

  /// Display features (cutouts, hinges) for obstacle avoidance.
  final List<ui.DisplayFeature> displayFeatures;

  /// Keyboard inset from bottom (viewInsets.bottom).
  final double keyboardInset;

  /// Extra bottom clearance reserved below the FAB inside [surfaceBounds].
  final double fabBottomInset;
  final WorkspaceButtonBounds? buttons;
  final WorkspaceLayoutDefaults? buttonSettings;

  /// Callback when top-left Navigation button is pressed.
  ///
  /// Opens navigation drawer with workspace destinations and dock settings.
  final VoidCallback onNavigationPressed;

  /// Callback when top-right Account button is pressed.
  ///
  /// Opens account menu with profile, notifications, preferences,
  /// change password, and sign out.
  final VoidCallback? onAccountPressed;

  /// Callback when global FAB is pressed.
  ///
  /// Opens global actions menu with AI Chat, Export, and other
  /// context-aware commands.
  final VoidCallback onGlobalActionsPressed;

  /// Current dock placement (optional).
  ///
  /// Used for future enhancements like adaptive FAB positioning.
  final String? dockPlacement;

  /// Whether to show the global FAB.
  ///
  /// Set to false to hide FAB in contexts where global actions
  /// are not available.
  final bool showFAB;

  @override
  Widget build(BuildContext context) {
    final resolved = buttons ?? _standaloneBounds(context);
    Widget target(Widget child) =>
        buttonSettings == null ? Center(child: child) : child;
    return Stack(
      fit: StackFit.expand,
      children: [
        workspace,
        if (showFAB && resolved.fab != null)
          Positioned.fromRect(
            rect: resolved.fab!.shift(Offset(0, -fabBottomInset)),
            child: _GlobalActionButton(
              onPressed: onGlobalActionsPressed,
              visualSize: buttonSettings?.fab.sizeDp ?? 56,
            ),
          ),
        if (!resolved.menu.isEmpty)
          Positioned.fromRect(
            rect: resolved.menu,
            child: target(
              UniversalFloatingButton(
                visualSize: buttonSettings?.primaryMenu.sizeDp,
                onPressed: onNavigationPressed,
                identifier: UxBindingScope.maybeOf(context)?.target
                    .append(['navigation'])
                    .encoded,
                semanticLabel: resolveSharedMessage(
                  context,
                  'workspace.navigation',
                  fallback: 'Navigation and dock settings',
                ),
                child: const Icon(Icons.menu),
              ),
            ),
          ),
        if (!resolved.account.isEmpty)
          Positioned.fromRect(
            rect: resolved.account,
            child: target(
              accountButton ??
                  UniversalFloatingButton(
                    visualSize: buttonSettings?.secondaryMenu.sizeDp,
                    onPressed: onAccountPressed!,
                    identifier: UxBindingScope.maybeOf(context)?.target
                        .append(['account'])
                        .encoded,
                    semanticLabel: resolveSharedMessage(
                      context,
                      'workspace.account',
                      fallback: 'Account and notifications',
                    ),
                    child: const Icon(Icons.account_circle),
                  ),
            ),
          ),
      ],
    );
  }

  WorkspaceButtonBounds _standaloneBounds(BuildContext context) {
    final hardware = ObstacleGeometry.fromFeatures(
      displayFeatures: displayFeatures,
    );
    final safe = DockGeometry.controlInsets(
      window: controlBounds,
      safe: safeInsets,
      gestures: MediaQuery.systemGestureInsetsOf(context),
      useSafeArea: useSafeArea,
      platform: Theme.of(context).platform,
      hardware: hardware,
    ).deflateRect(controlBounds);
    final bounds = Rect.fromLTRB(
      safe.left,
      safe.top,
      safe.right,
      (controlBounds.bottom - keyboardInset).clamp(safe.top, safe.bottom),
    );
    return DockGeometry.resolveButtons(
      bounds: bounds,
      showFAB: showFAB,
      hardware: hardware,
    );
  }
}

/// Global action button (FAB-style) for the workspace shell.
///
/// A circular button that opens the global actions menu
/// with AI Chat, Export, and other context-aware commands.
class _GlobalActionButton extends StatelessWidget {
  const _GlobalActionButton({
    required this.onPressed,
    required this.visualSize,
  });

  final double visualSize;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      button: true,
      identifier: UxBindingScope.maybeOf(context)?.target
          .append(['actions'])
          .encoded,
      excludeSemantics: true,
      onTap: onPressed,
      label: resolveSharedMessage(
        context,
        'workspace.actions',
        fallback: 'Global actions',
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Center(
            child: Container(
              width: visualSize,
              height: visualSize,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.apps,
                  size: 24,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
