/// Adaptive workspace renderer with size class computation.
///
/// Wraps workspace content with NativeWorkspaceShell, computes workspace size
/// class from window width, and resolves auto dock placement.
library;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dock_geometry.dart';
import 'dock_placement.dart';
import 'dock_settings_dialog.dart';
import 'native_workspace_shell.dart';
import 'workspace_size_class.dart';

/// Adaptive workspace renderer with automatic size class detection.
///
/// This widget:
/// 1. Measures window width from MediaQuery
/// 2. Computes WorkspaceSizeClass from width
/// 3. Loads user's dock placement preference from SharedPreferences
/// 4. Resolves DockPlacement.auto to concrete placement
/// 5. Calculates DockGeometry
/// 6. Wraps content with NativeWorkspaceShell
///
/// Usage:
/// ```dart
/// AdaptiveWorkspaceRenderer(
///   workspaceContent: (surfaceBounds) => MyWorkspace(bounds: surfaceBounds),
///   onNavigationPressed: () => openDrawer(),
///   onAccountPressed: () => openAccount(),
///   onGlobalActionsPressed: () => openActions(),
/// )
/// ```
class AdaptiveWorkspaceRenderer extends StatefulWidget {
  const AdaptiveWorkspaceRenderer({
    super.key,
    required this.workspaceContent,
    required this.onNavigationPressed,
    required this.onAccountPressed,
    required this.onGlobalActionsPressed,
    this.showFAB = true,
  });

  /// Builder for workspace content that receives computed surface bounds.
  ///
  /// The surfaceBounds represent the usable area after dock, safe insets,
  /// and hinge clearance. Use these bounds to position panels and calculate
  /// multi-pane layouts.
  final Widget Function(Rect surfaceBounds) workspaceContent;

  /// Callback when top-left Navigation button is pressed.
  ///
  /// Should open navigation drawer with destinations and dock settings.
  final VoidCallback onNavigationPressed;

  /// Callback when top-right Account button is pressed.
  final VoidCallback onAccountPressed;

  /// Callback when global FAB is pressed.
  final VoidCallback onGlobalActionsPressed;

  /// Whether to show the global FAB.
  final bool showFAB;

  @override
  State<AdaptiveWorkspaceRenderer> createState() =>
      _AdaptiveWorkspaceRendererState();
}

class _AdaptiveWorkspaceRendererState extends State<AdaptiveWorkspaceRenderer> {
  DockPlacement _userPlacement = DockPlacement.auto;
  bool _preferencesLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadDockPlacement();
  }

  Future<void> _loadDockPlacement() async {
    final prefs = await SharedPreferences.getInstance();
    final savedValue = prefs.getString('workspace_dock_placement');

    if (savedValue != null) {
      // Parse saved placement
      final parsed = DockPlacement.values.firstWhere(
        (p) => p.name == savedValue,
        orElse: () => DockPlacement.auto,
      );
      setState(() {
        _userPlacement = parsed;
        _preferencesLoaded = true;
      });
    } else {
      setState(() {
        _preferencesLoaded = true;
      });
    }
  }

  Future<void> _saveDockPlacement(DockPlacement placement) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('workspace_dock_placement', placement.name);
    setState(() {
      _userPlacement = placement;
    });
  }

  void _openDockSettings() {
    final windowSize = MediaQuery.sizeOf(context);
    final int sizeClass = WorkspaceSizeClass.fromWidth(windowSize.width);

    showDialog<void>(
      context: context,
      builder: (context) => DockSettingsDialog(
        currentPlacement: _userPlacement,
        currentSizeClass: sizeClass,
        onPlacementChanged: _saveDockPlacement,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_preferencesLoaded) {
      // Show loading state while preferences load
      return const Material(
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final windowSize = MediaQuery.sizeOf(context);
    final safeInsets = MediaQuery.paddingOf(context);
    final textDirection = Directionality.of(context);

    // Compute workspace size class from window width BEFORE dock deductions
    // Note: sizeClass is computed but not used directly here - it determines
    // how auto placement resolves in DockGeometry.calculate

    // Create dock configuration with user's placement preference
    final dockConfig = DockConfiguration(
      placement: _userPlacement,
      breakpointCompactToMedium: 600.0,
    );

    // Calculate dock geometry (resolves auto placement)
    final geometry = DockGeometry.calculate(
      config: dockConfig,
      availableSize: windowSize,
      safeInsets: safeInsets,
      textDirection: textDirection,
    );

    // Build workspace content with computed surface bounds
    final workspaceWidget = widget.workspaceContent(geometry.surfaceBounds);

    // Wrap with shell and enhanced navigation handler
    return NativeWorkspaceShell(
      workspace: workspaceWidget,
      surfaceBounds: geometry.surfaceBounds,
      onNavigationPressed: _openDockSettings,
      onAccountPressed: widget.onAccountPressed,
      onGlobalActionsPressed: widget.onGlobalActionsPressed,
      dockPlacement: geometry.resolvedPlacement.name,
      showFAB: widget.showFAB,
    );
  }
}
