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
import 'workspace_layout_defaults.dart';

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
    this.loadLayoutDefaults,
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
  final WorkspaceLayoutDefaultsLoader? loadLayoutDefaults;

  @override
  State<AdaptiveWorkspaceRenderer> createState() =>
      _AdaptiveWorkspaceRendererState();
}

class _AdaptiveWorkspaceRendererState extends State<AdaptiveWorkspaceRenderer> {
  WorkspaceLayoutDefaults _defaults = const WorkspaceLayoutDefaults();
  DockPlacement? _placementOverride;
  bool? _safeAreaOverride;
  double? _dockOverride;
  double? _titleOverride;
  double? _toolbarOverride;
  double? _fontOverride;
  DockPlacement get _userPlacement => _placementOverride ?? _defaults.placement;
  bool get _useSafeArea => _safeAreaOverride ?? _defaults.useSafeArea;
  BarHeights get _barHeights => BarHeights(
    dockThickness: _dockOverride ?? _defaults.barHeights.dockThickness,
    titleBarHeight: _titleOverride ?? _defaults.barHeights.titleBarHeight,
    toolbarHeight: _toolbarOverride ?? _defaults.barHeights.toolbarHeight,
    titleFontSize: _fontOverride ?? _defaults.barHeights.titleFontSize,
  );
  int _defaultsGeneration = 0;
  bool _settingsOpen = false;
  (int, WorkspaceLayoutDefaults)? _pendingDefaults;

  static const _placementKey = 'workspace_dock_placement';
  static const _useSafeAreaKey = 'workspace_use_safe_area';
  static const _dockThicknessKey = 'workspace_dock_thickness';
  static const _titleHeightKey = 'workspace_title_height';
  static const _toolbarHeightKey = 'workspace_toolbar_height';
  static const _titleFontSizeKey = 'workspace_title_font_size';

  bool _placementChanged = false;
  bool _useSafeAreaChanged = false;
  bool _dockChanged = false;
  bool _titleChanged = false;
  bool _toolbarChanged = false;
  bool _fontChanged = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    _loadDefaults();
  }

  @override
  void didUpdateWidget(covariant AdaptiveWorkspaceRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadLayoutDefaults != widget.loadLayoutDefaults) {
      _pendingDefaults = null;
      if (!_settingsOpen) _defaults = const WorkspaceLayoutDefaults();
      _loadDefaults();
      if (_settingsOpen) {
        _pendingDefaults = (
          _defaultsGeneration,
          const WorkspaceLayoutDefaults(),
        );
      }
    }
  }

  Future<void> _loadDefaults() async {
    final generation = ++_defaultsGeneration;
    final loader = widget.loadLayoutDefaults;
    if (loader == null) return;
    try {
      final defaults = await loader();
      if (mounted && generation == _defaultsGeneration) {
        if (_settingsOpen) {
          _pendingDefaults = (generation, defaults);
        } else {
          setState(() => _defaults = defaults);
        }
      }
    } catch (_) {
      // Layout stays usable with its built-in fallback and local overrides.
    }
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

    if (!mounted) return;

    setState(() {
      // Parse saved placement. Falls back to auto for invalid values,
      // including legacy "topBar" which is no longer supported.
      if (!_placementChanged && savedPlacement != null) {
        _placementOverride =
            DockPlacement.values
                .where((p) => p.name == savedPlacement)
                .firstOrNull ??
            DockPlacement.auto;
      }
      if (!_useSafeAreaChanged) _safeAreaOverride = savedUseSafeArea;
      if (!_dockChanged) _dockOverride = savedDockThickness;
      if (!_titleChanged) _titleOverride = savedTitleHeight;
      if (!_toolbarChanged) _toolbarOverride = savedToolbarHeight;
      if (!_fontChanged) _fontOverride = savedTitleFontSize;
    });
  }

  Future<void> _saveDockPlacement(DockPlacement placement) async {
    _placementChanged = true;
    setState(() => _placementOverride = placement);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_placementKey, placement.name);
    } on MissingPluginException {
      // Keep the selection for this window.
    }
  }

  Future<void> _saveUseSafeArea(bool useSafeArea) async {
    _useSafeAreaChanged = true;
    setState(() => _safeAreaOverride = useSafeArea);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_useSafeAreaKey, useSafeArea);
    } on MissingPluginException {
      // Keep the selection for this window.
    }
  }

  Future<void> _saveBarHeights(BarHeights barHeights) async {
    final previous = _barHeights;
    final changedDock = previous.dockThickness != barHeights.dockThickness;
    final changedTitle = previous.titleBarHeight != barHeights.titleBarHeight;
    final changedToolbar = previous.toolbarHeight != barHeights.toolbarHeight;
    final changedFont = previous.titleFontSize != barHeights.titleFontSize;
    _dockChanged |= changedDock;
    _titleChanged |= changedTitle;
    _toolbarChanged |= changedToolbar;
    _fontChanged |= changedFont;
    setState(() {
      if (changedDock) _dockOverride = barHeights.dockThickness;
      if (changedTitle) _titleOverride = barHeights.titleBarHeight;
      if (changedToolbar) _toolbarOverride = barHeights.toolbarHeight;
      if (changedFont) _fontOverride = barHeights.titleFontSize;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      Future<void> save(String key, double? value) async {
        if (value == null) {
          await prefs.remove(key);
        } else {
          await prefs.setDouble(key, value);
        }
      }

      if (changedDock) await save(_dockThicknessKey, barHeights.dockThickness);
      if (changedTitle) await save(_titleHeightKey, barHeights.titleBarHeight);
      if (changedToolbar) {
        await save(_toolbarHeightKey, barHeights.toolbarHeight);
      }
      if (changedFont) await save(_titleFontSizeKey, barHeights.titleFontSize);
    } on MissingPluginException {
      // Keep the selection for this window.
    }
  }

  Future<void> _resetBarHeights() async {
    _dockChanged = _titleChanged = _toolbarChanged = _fontChanged = true;
    setState(() {
      _dockOverride = null;
      _titleOverride = null;
      _toolbarOverride = null;
      _fontOverride = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in [
        _dockThicknessKey,
        _titleHeightKey,
        _toolbarHeightKey,
        _titleFontSizeKey,
      ]) {
        await prefs.remove(key);
      }
    } on MissingPluginException {
      // Reset for this window when platform storage is unavailable.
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

  WorkspaceBar? _cachedSourceBar;
  WorkspaceBar? _cachedBar;
  double? _cachedThreshold;

  WorkspaceBar get _bar {
    final original = widget.bar ?? DockGeometry.defaultBar;
    final threshold = _defaults.minWidthForSideDock;
    if (threshold == null || threshold == original.minWidthForSideDock) {
      return original;
    }
    if (identical(_cachedSourceBar, original) &&
        _cachedThreshold == threshold &&
        _cachedBar != null) {
      return _cachedBar!;
    }
    _cachedSourceBar = original;
    _cachedThreshold = threshold;
    return _cachedBar = WorkspaceBar(
      minCol: original.minCol,
      span: original.span,
      weight: original.weight,
      behaviour: original.behaviour,
      alignment: original.alignment,
      anchor: original.anchor,
      collapseOrder: original.collapseOrder,
      dock: original.dock,
      minWidthForSideDock: threshold,
    );
  }

  final _settings = ValueNotifier<(double, WorkspaceBar)?>(null);

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  void _openDockSettings(Size size) {
    if (_settingsOpen) return;
    _settingsOpen = true;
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
            defaultBarHeights: _defaults.barHeights,
            onResetBarHeights: _resetBarHeights,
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
    ).whenComplete(() {
      _settingsOpen = false;
      final pending = _pendingDefaults;
      _pendingDefaults = null;
      if (mounted && pending != null && pending.$1 == _defaultsGeneration) {
        setState(() => _defaults = pending.$2);
      }
    });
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
        config: DockConfiguration(
          placement: _userPlacement,
          breakpointCompactToMedium: _defaults.breakpointCompactToMedium,
        ),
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
