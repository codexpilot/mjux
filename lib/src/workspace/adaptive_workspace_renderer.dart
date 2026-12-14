import 'package:flutter/services.dart' show MissingPluginException;
import 'package:jcore/jux.dart' show WorkspaceBar;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layout/bar_layout.dart';
import 'dock_geometry.dart';
import 'dock_placement.dart';
import 'dock_settings_dialog.dart';
import 'native_workspace_shell.dart';
import 'workspace_size_class.dart';

/// Lays out one shell using its actual bounds, including when embedded in a tab.
class AdaptiveWorkspaceRenderer extends StatefulWidget {
  const AdaptiveWorkspaceRenderer({
    super.key,
    required this.layout,
    required this.onNavigationPressed,
    required this.accountButton,
    required this.onGlobalActionsPressed,
    this.showFAB = true,
    this.bar,
  });

  final Widget Function(
    DockGeometry geometry,
    Size size,
    VoidCallback openSettings,
  )
  layout;
  final Widget accountButton;
  final VoidCallback onNavigationPressed;
  final VoidCallback onGlobalActionsPressed;
  final bool showFAB;
  final WorkspaceBar? bar;

  @override
  State<AdaptiveWorkspaceRenderer> createState() =>
      _AdaptiveWorkspaceRendererState();
}

class _AdaptiveWorkspaceRendererState extends State<AdaptiveWorkspaceRenderer> {
  DockPlacement _userPlacement = DockPlacement.auto;
  static const _preferenceKey = 'workspace_dock_placement';
  bool _placementChanged = false;

  @override
  void initState() {
    super.initState();
    _loadDockPlacement();
  }

  Future<void> _loadDockPlacement() async {
    String? saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      saved = prefs.getString(_preferenceKey);
    } on MissingPluginException {
      // Embedded workspaces can run without platform storage.
    }
    if (!mounted || _placementChanged) return;
    setState(() {
      _userPlacement = DockPlacement.values.firstWhere(
        (p) => p.name == saved,
        orElse: () => DockPlacement.auto,
      );
    });
  }

  Future<void> _saveDockPlacement(DockPlacement placement) async {
    _placementChanged = true;
    setState(() => _userPlacement = placement);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_preferenceKey, placement.name);
    } on MissingPluginException {
      // Keep the selection for this window.
    }
  }

  WorkspaceBar get _bar => widget.bar ?? DockGeometry.defaultBar;
  final _settings = ValueNotifier<(double, WorkspaceBar)?>(null);

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  void _openDockSettings(Size size) {
    _settings.value = (size.width, _bar);
    showDialog<void>(
      context: context,
      builder: (context) => ValueListenableBuilder(
        valueListenable: _settings,
        builder: (context, bounds, _) {
          final (width, bar) = bounds!;
          return DockSettingsDialog(
            currentPlacement: _userPlacement,
            currentSizeClass: WorkspaceSizeClass.fromWidth(width),
            sideDockBlockedThrough: bar.allowsSideDock(width)
                ? null
                : bar.minWidthForSideDock,
            onPlacementChanged: _saveDockPlacement,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      // Dialog routes live outside the embedded workspace's constraints.
      if (_settings.value != null && _settings.value != (size.width, _bar)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _settings.value = (size.width, _bar);
        });
      }
      final safe = MediaQuery.paddingOf(context);
      final geometry = DockGeometry.calculate(
        bar: _bar,
        config: DockConfiguration(placement: _userPlacement),
        availableSize: size,
        safeInsets: safe,
        textDirection: Directionality.of(context),
      );
      return NativeWorkspaceShell(
        workspace: WorkspaceBars(
          bar: _bar,
          capacity: _bar.capacityFor(
            size.width,
            sideDock: geometry.resolvedPlacement.isSide,
            horizontalInsets: safe.horizontal,
          ),
          child: widget.layout(geometry, size, () => _openDockSettings(size)),
        ),
        surfaceBounds: geometry.surfaceBounds,
        onNavigationPressed: widget.onNavigationPressed,
        accountButton: widget.accountButton,
        onGlobalActionsPressed: widget.onGlobalActionsPressed,
        dockPlacement: geometry.resolvedPlacement.name,
        showFAB: widget.showFAB,
      );
    },
  );
}
