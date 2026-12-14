/// Native workspace shell with universal two-button pattern.
///
/// Implements the three-layer z-index system:
/// - Layer 1000: Universal buttons (Navigation, Account)
/// - Layer 500: Panel floating buttons (optional, reserved)
/// - Layer 0: Workspace content (dock, panels)
library;

import 'package:material_ui/material_ui.dart';

import 'dock_geometry.dart';
import 'universal_button.dart';

/// Main application shell for native workspaces.
///
/// Provides two fixed corner buttons and one global FAB that persist
/// across all workspace destinations, panels, and dock placements.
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
    required this.onNavigationPressed,
    this.onAccountPressed,
    required this.onGlobalActionsPressed,
    this.dockPlacement,
    this.accountButton,
    this.showFAB = true,
  }) : assert(
         (accountButton == null) != (onAccountPressed == null),
         'Provide an account button or its callback.',
       );

  /// The complete workspace content (dock + panels).
  final Widget workspace;
  final Widget? accountButton;

  /// Usable surface area after dock, safe insets, keyboard, and hinge.
  ///
  /// The FAB is positioned within this rectangle to avoid overlap
  /// with system UI and dock.
  final Rect surfaceBounds;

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
    final safeInsets = MediaQuery.paddingOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Layer 0: Workspace content (dock + panels)
        workspace,

        // Layer 500: Global FAB
        if (showFAB)
          Positioned.fromRect(
            rect: Rect.fromLTRB(
              surfaceBounds.left,
              surfaceBounds.top,
              surfaceBounds.right,
              (surfaceBounds.bottom - MediaQuery.viewInsetsOf(context).bottom)
                  .clamp(surfaceBounds.top, surfaceBounds.bottom),
            ),
            child: Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _GlobalActionButton(onPressed: onGlobalActionsPressed),
              ),
            ),
          ),

        // Keep both controls centered within the title row's reserved corners.
        Positioned(
          top: safeInsets.top,
          left: safeInsets.left,
          width: kCornerReservation,
          height: kPanelBarHeight,
          child: Center(
            child: UniversalFloatingButton(
              onPressed: onNavigationPressed,
              semanticLabel: 'Navigation and dock settings',
              child: const Icon(Icons.menu),
            ),
          ),
        ),
        Positioned(
          top: safeInsets.top,
          right: safeInsets.right,
          width: kCornerReservation,
          height: kPanelBarHeight,
          child: Center(
            child:
                accountButton ??
                UniversalFloatingButton(
                  onPressed: onAccountPressed!,
                  semanticLabel: 'Account and notifications',
                  child: const Icon(Icons.account_circle),
                ),
          ),
        ),
      ],
    );
  }
}

/// Global action button (FAB-style) for the workspace shell.
///
/// A 56×56dp circular button that opens the global actions menu
/// with AI Chat, Export, and other context-aware commands.
class _GlobalActionButton extends StatelessWidget {
  const _GlobalActionButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      button: true,
      label: 'Global actions',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: Container(
            width: 56,
            height: 56,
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
    );
  }
}
