import 'dart:math' as math;
import 'dart:ui' show DisplayFeature;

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
    double keyboardInset,
    List<DisplayFeature> displayFeatures,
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
  bool _useSafeArea = true;
  BarHeights _barHeights = const BarHeights();

  static const _placementKey = 'workspace_dock_placement';
  static const _useSafeAreaKey = 'workspace_use_safe_area';
  static const _dockThicknessKey = 'workspace_dock_thickness';
  static const _titleHeightKey = 'workspace_title_height';
  static const _toolbarHeightKey = 'workspace_toolbar_height';
  static const _titleFontSizeKey = 'workspace_title_font_size';

  bool _placementChanged = false;
  bool _useSafeAreaChanged = false;
  bool _barHeightsChanged = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    String? savedPlacement;
    bool? savedUseSafeArea;
    double? savedDockThickness;
    double? savedTitleHeight;
    double? savedToolbarHeight;
    double? savedTitleFontSize;

    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.get(_placementKey) case final String value) {
        savedPlacement = value;
      }
      if (prefs.get(_useSafeAreaKey) case final bool value) {
        savedUseSafeArea = value;
      }
      double? dimension(String key, double min, double max) {
        final value = prefs.get(key);
        if (value is! num || !value.isFinite || value < min || value > max) {
          return null;
        }
        return value.toDouble();
      }

      savedDockThickness = dimension(_dockThicknessKey, 32, 72);
      savedTitleHeight = dimension(_titleHeightKey, 36, 80);
      savedToolbarHeight = dimension(_toolbarHeightKey, 36, 80);
      savedTitleFontSize = dimension(_titleFontSizeKey, 12, 36);
    } on MissingPluginException {
      // Embedded workspaces can run without platform storage.
    }

    if (!mounted ||
        _placementChanged ||
        _useSafeAreaChanged ||
        _barHeightsChanged) {
      return;
    }

    setState(() {
      // Parse saved placement. Falls back to auto for invalid values,
      // including legacy "topBar" which is no longer supported.
      _userPlacement = DockPlacement.values.firstWhere(
        (p) => p.name == savedPlacement,
        orElse: () => DockPlacement.auto,
      );
      _useSafeArea = savedUseSafeArea ?? true;
      _barHeights = BarHeights(
        dockThickness: savedDockThickness,
        titleBarHeight: savedTitleHeight ?? 50.0,
        toolbarHeight: savedToolbarHeight ?? 50.0,
        titleFontSize: savedTitleFontSize,
      );
    });
  }

  Future<void> _saveDockPlacement(DockPlacement placement) async {
    _placementChanged = true;
    setState(() => _userPlacement = placement);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_placementKey, placement.name);
    } on MissingPluginException {
      // Keep the selection for this window.
    }
  }

  Future<void> _saveUseSafeArea(bool useSafeArea) async {
    _useSafeAreaChanged = true;
    setState(() => _useSafeArea = useSafeArea);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_useSafeAreaKey, useSafeArea);
    } on MissingPluginException {
      // Keep the selection for this window.
    }
  }

  Future<void> _saveBarHeights(BarHeights barHeights) async {
    _barHeightsChanged = true;
    setState(() => _barHeights = barHeights);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (barHeights.dockThickness != null) {
        await prefs.setDouble(_dockThicknessKey, barHeights.dockThickness!);
      } else {
        await prefs.remove(_dockThicknessKey);
      }
      await prefs.setDouble(_titleHeightKey, barHeights.titleBarHeight);
      await prefs.setDouble(_toolbarHeightKey, barHeights.toolbarHeight);
      if (barHeights.titleFontSize != null) {
        await prefs.setDouble(_titleFontSizeKey, barHeights.titleFontSize!);
      } else {
        await prefs.remove(_titleFontSizeKey);
      }
    } on MissingPluginException {
      // Keep the selection for this window.
    }
  }

  // Resolve text growth without writing it back to the user's preferences.
  BarHeights _measuredBars(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    double lineHeight(TextStyle? style) {
      final painter = TextPainter(
        text: TextSpan(text: 'Mg', style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    return _barHeights.copyWith(
      titleBarHeight: math.max(
        _barHeights.titleBarHeight,
        lineHeight(
              text.titleLarge?.copyWith(fontSize: _barHeights.titleFontSize),
            ) +
            8,
      ),
      toolbarHeight: math.max(
        _barHeights.toolbarHeight,
        lineHeight(text.labelLarge) + 16,
      ),
    );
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
            currentUseSafeArea: _useSafeArea,
            currentBarHeights: _barHeights,
            defaultThickness: bar.dock.span.toNum().toDouble(),
            currentSizeClass: WorkspaceSizeClass.fromWidth(width),
            sideDockBlockedThrough: bar.allowsSideDock(width)
                ? null
                : bar.minWidthForSideDock,
            onPlacementChanged: _saveDockPlacement,
            onUseSafeAreaChanged: _saveUseSafeArea,
            onBarHeightsChanged: _saveBarHeights,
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
      final platform = Theme.of(context).platform;

      // Read display features and keyboard inset for obstacle-aware geometry
      final displayFeatures = MediaQuery.of(context).displayFeatures;
      final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

      final geometry = DockGeometry.calculate(
        bar: _bar,
        config: DockConfiguration(placement: _userPlacement),
        controlsConfig: WorkspaceControls(useSafeArea: _useSafeArea),
        availableSize: size,
        safeInsets: safe,
        textDirection: Directionality.of(context),
        targetPlatform: platform,
        barHeights: _measuredBars(context),
        keyboardInset: keyboardInset,
        gestureInsets: MediaQuery.systemGestureInsetsOf(context),
        showFAB: widget.showFAB,
        displayFeatures: displayFeatures,
      );

      // Calculate capacity using the measured surface width.
      // The dock's space is already accounted for in surfaceBounds,
      // so we pass the total excluded width as horizontalInsets.
      final capacity = _bar.capacityFor(
        size.width,
        horizontalInsets: size.width - geometry.surfaceBounds.width,
        sideDock: false, // Already counted in geometry calculation
      );

      return NativeWorkspaceShell(
        workspace: WorkspaceBars(
          bar: _bar,
          capacity: capacity,
          geometry: geometry,
          child: widget.layout(
            geometry,
            size,
            () => _openDockSettings(size),
            keyboardInset,
            displayFeatures,
          ),
        ),
        surfaceBounds: geometry.surfaceBounds,
        buttons: geometry.buttons,
        controlBounds: geometry.controlBounds,
        safeInsets: safe,
        useSafeArea: _useSafeArea,
        onNavigationPressed: widget.onNavigationPressed,
        accountButton: widget.accountButton,
        onGlobalActionsPressed: widget.onGlobalActionsPressed,
        dockPlacement: geometry.resolvedPlacement.name,
        displayFeatures: displayFeatures,
        keyboardInset: keyboardInset,
        showFAB: widget.showFAB,
      );
    },
  );
}
