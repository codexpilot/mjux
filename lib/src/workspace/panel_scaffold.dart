/// Panel scaffold that integrates with native workspace shell.
///
/// Provides AppBar configuration that reserves corner space for
/// universal buttons based on dock placement.
library;

import 'package:material_ui/material_ui.dart';

import 'dock_placement.dart';

// Re-export DockPlacement for backward compatibility
export 'dock_placement.dart' show DockPlacement;

/// Helper for calculating panel header space reservations.
///
/// Panels must reserve corner zones where universal buttons float.
/// The required space depends on dock placement:
///
/// - Left rail: 0dp leading, 64dp trailing (Account button on right)
/// - Right rail: 64dp leading, 0dp trailing (Navigation button on left)
/// - Bottom bar: 64dp leading, 64dp trailing (both buttons visible)
/// - Hidden drawer: 64dp leading, 64dp trailing (both buttons visible)
class PanelHeaderInsets {
  const PanelHeaderInsets({
    required this.leadingReservation,
    required this.trailingReservation,
  });

  /// Space to reserve on the left side of the header.
  final double leadingReservation;

  /// Space to reserve on the right side of the header.
  final double trailingReservation;

  /// Calculate insets for the given dock placement.
  factory PanelHeaderInsets.forDockPlacement(DockPlacement placement) {
    switch (placement) {
      case DockPlacement.leftRail:
        // Left rail covers Navigation button, reserve space for Account
        return const PanelHeaderInsets(
          leadingReservation: 0,
          trailingReservation: 64,
        );
      case DockPlacement.rightRail:
        // Right rail covers Account button, reserve space for Navigation
        return const PanelHeaderInsets(
          leadingReservation: 64,
          trailingReservation: 0,
        );
      case DockPlacement.bottomBar:
      case DockPlacement.hiddenDrawer:
        // Both buttons visible, reserve both corners
        return const PanelHeaderInsets(
          leadingReservation: 64,
          trailingReservation: 64,
        );
      case DockPlacement.auto:
        // Auto should be resolved to a concrete placement before this method.
        // If you're seeing this error, resolve placement with DockGeometry.calculate first.
        throw ArgumentError(
          'DockPlacement.auto must be resolved to a concrete placement '
          'before calculating panel header insets. '
          'Use DockGeometry.calculate to resolve auto placement.',
        );
    }
  }
}

/// Scaffold for panels that integrates with native workspace shell.
///
/// Provides an AppBar that:
/// - Centers on the same row as universal buttons (60dp toolbar height)
/// - Reserves corner space for floating buttons
/// - Supports panel-specific title and actions
///
/// Usage:
/// ```dart
/// PanelScaffold(
///   dockPlacement: DockPlacement.bottomBar,
///   title: 'ModelX Collection',
///   actions: [
///     IconButton(icon: Icon(Icons.refresh), onPressed: onRefresh),
///     IconButton(icon: Icon(Icons.add), onPressed: onCreate),
///   ],
///   body: collectionListView,
/// )
/// ```
class PanelScaffold extends StatelessWidget {
  const PanelScaffold({
    super.key,
    required this.title,
    required this.body,
    this.dockPlacement = DockPlacement.bottomBar,
    this.actions = const [],
    this.leading,
    this.bottom,
    this.floatingActionButton,
    this.backgroundColor,
  });

  /// Panel title displayed in AppBar.
  final String title;

  /// Panel content.
  final Widget body;

  /// Current dock placement (determines corner reservations).
  final DockPlacement dockPlacement;

  /// Actions displayed in AppBar (before corner reservation).
  final List<Widget> actions;

  /// Leading widget (typically Back button for panel history).
  ///
  /// Note: This is different from the universal Navigation button.
  /// It's for panel-level back navigation (e.g., Inspection → Collection).
  final Widget? leading;

  /// Optional widget to display below the AppBar (e.g., tabs).
  final PreferredSizeWidget? bottom;

  /// Optional FAB for panel-specific actions (z-index 500).
  final Widget? floatingActionButton;

  /// Background color for the scaffold.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final insets = PanelHeaderInsets.forDockPlacement(dockPlacement);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        // Center actions on the same row as 44dp universal buttons
        // 44dp button + 8dp top margin + 8dp bottom margin = 60dp
        toolbarHeight: 44 + 2 * 8,
        automaticallyImplyLeading: false,

        // Reserve leading space for Navigation button (if not covered by rail)
        leadingWidth: leading != null
            ? null // Let Flutter calculate width for explicit leading widget
            : insets.leadingReservation,
        leading: leading ?? const SizedBox.shrink(),

        // No spacing between leading and title
        titleSpacing: 0,
        title: Text(
          title,
          overflow: TextOverflow.ellipsis,
        ),

        // Actions with trailing space for Account button (if not covered by rail)
        actions: [
          ...actions,
          SizedBox(width: insets.trailingReservation),
        ],

        bottom: bottom,
      ),
      body: body,
      floatingActionButton: floatingActionButton,
    );
  }
}
