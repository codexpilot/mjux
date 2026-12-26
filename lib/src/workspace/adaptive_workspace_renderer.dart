import 'dart:math' as math;
import 'dart:ui' show DisplayFeature;

import 'package:jcore/data.dart' show Numeric;
import 'package:jcore/jux.dart' show IBar, WorkspaceBar;
import 'package:material_ui/material_ui.dart';

import '../layout/bar_layout.dart';
import 'dock_geometry.dart';
import 'dock_placement.dart';
import 'dock_settings_dialog.dart';
import 'native_workspace_shell.dart';
import 'workspace_size_class.dart';
import 'workspace_layout_defaults.dart';
import 'workspace_layout_preferences.dart';

/// Lays out one shell using its actual bounds, including when embedded in a tab.
class AdaptiveWorkspaceRenderer extends StatefulWidget {
  const AdaptiveWorkspaceRenderer({
    super.key,
    required this.layout,
    required this.onNavigationPressed,
    required this.accountButton,
    required this.onGlobalActionsPressed,
    this.showFAB = true,
    this.fabBottomInset = 0.0,
    this.bar,
    this.loadLayoutDefaults,
    this.layoutPreferences,
    this.preferenceController,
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
  final double fabBottomInset;
  final WorkspaceBar? bar;
  final WorkspaceLayoutDefaultsLoader? loadLayoutDefaults;
  final Map<String, Object?>? layoutPreferences;
  final WorkspaceLayoutPreferences? preferenceController;

  @override
  State<AdaptiveWorkspaceRenderer> createState() =>
      _AdaptiveWorkspaceRendererState();
}

class _AdaptiveWorkspaceRendererState extends State<AdaptiveWorkspaceRenderer> {
  WorkspaceLayoutDefaults? _source;
  WorkspaceLayoutDefaults _defaults = const WorkspaceLayoutDefaults();
  late WorkspaceLayoutPreferences _preferences;
  String? _reportedError;
  WorkspaceLayoutDefaults get _requested => _preferences.overrides.isEmpty
      ? _defaults
      : _defaults.withOverrides(_preferences.overrides);

  void _bindPreferences() {
    _reportedError = null;
    _preferences = widget.preferenceController ?? WorkspaceLayoutPreferences();
    _preferences.addListener(_preferencesChanged);
    _reportError();
  }

  void _preferencesChanged() {
    setState(() {});
    _reportError();
  }

  void _reportError() {
    final message = _preferences.error;
    if (message == _reportedError) return;
    _reportedError = message;
    if (message == null) return;
    final owner = _preferences;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || owner != _preferences || owner.error != message) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(message)));
    });
  }

  int _defaultsGeneration = 0;
  bool _settingsOpen = false;
  (int, WorkspaceLayoutDefaults?)? _pendingDefaults;

  @override
  void initState() {
    super.initState();
    _bindPreferences();
    _loadDefaults();
  }

  @override
  void didUpdateWidget(covariant AdaptiveWorkspaceRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferenceController != widget.preferenceController) {
      _preferences.removeListener(_preferencesChanged);
      if (oldWidget.preferenceController == null) _preferences.dispose();
      _bindPreferences();
    }
    if (oldWidget.loadLayoutDefaults != widget.loadLayoutDefaults) {
      _pendingDefaults = null;
      if (!_settingsOpen) _source = null;
      _loadDefaults();
      if (_settingsOpen) {
        _pendingDefaults = (_defaultsGeneration, null);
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
          setState(() => _source = defaults);
        }
      }
    } catch (_) {
      // Layout stays usable with its built-in fallback and local overrides.
    }
  }

  // Resolve text growth without writing it back to the user's preferences.
  BarHeights _measuredBars(BuildContext context, BarHeights bars) {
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

    return bars.copyWith(
      titleBarHeight: math.max(
        bars.titleBarHeight,
        lineHeight(text.titleLarge?.copyWith(fontSize: bars.titleFontSize)) + 8,
      ),
      toolbarHeight: math.max(
        bars.toolbarHeight,
        lineHeight(text.labelLarge) + 16,
      ),
    );
  }

  WorkspaceBar? _cachedSourceBar;
  WorkspaceBar? _cachedBar;
  double? _cachedThreshold;
  double? _cachedSpan;

  WorkspaceBar get _bar {
    final original = widget.bar ?? DockGeometry.defaultBar;
    final threshold =
        _defaults.minWidthForSideDock ?? original.minWidthForSideDock;
    final span = _defaults.span ?? IBar.defaultSpan.toDouble();
    final largerSpan = span > original.span.toNum();
    if (!largerSpan && threshold == original.minWidthForSideDock) {
      return original;
    }
    if (identical(_cachedSourceBar, original) &&
        _cachedThreshold == threshold &&
        _cachedSpan == span &&
        _cachedBar != null) {
      return _cachedBar!;
    }
    _cachedSourceBar = original;
    _cachedThreshold = threshold;
    _cachedSpan = span;
    return _cachedBar = WorkspaceBar(
      minCol: original.minCol,
      span: largerSpan ? Numeric.from(span) : original.span,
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
    _preferences.removeListener(_preferencesChanged);
    if (widget.preferenceController == null) _preferences.dispose();
    _settings.dispose();
    super.dispose();
  }

  void _openDockSettings(Size size) {
    if (_settingsOpen) return;
    _settingsOpen = true;
    // Compare edits with what the user opened. A fold or rotation can
    // change inherited values while this separate dialog route is visible.
    final current = _requested;
    final inherited = _defaults;
    final owner = _preferences;
    var previousBars = current.barHeights;
    Future<void> save(
      Map<String, Object?> changes, {
      WorkspacePreferenceReset? reset,
    }) async {
      if (!mounted || _preferences != owner) return;
      await owner.apply(changes, resets: {?reset});
    }

    _settings.value = (size.width, _bar);
    showDialog<void>(
      context: context,
      builder: (context) => ValueListenableBuilder(
        valueListenable: _settings,
        builder: (context, bounds, _) {
          final (width, bar) = bounds!;
          return DockSettingsDialog(
            currentPlacement: current.visiblePlacement,
            defaultPlacement: inherited.visiblePlacement,
            defaultUseSafeArea: inherited.useSafeArea,
            onResetNavigation: () =>
                save(const {}, reset: WorkspacePreferenceReset.navigation),
            onResetPositions: owner.isLegacy
                ? null
                : () =>
                      save(const {}, reset: WorkspacePreferenceReset.positions),
            onResetAll: owner.isLegacy
                ? null
                : () {
                    previousBars = inherited.barHeights;
                    return save(const {}, reset: WorkspacePreferenceReset.all);
                  },
            currentUseSafeArea: current.useSafeArea,
            currentBarHeights: current.barHeights,
            defaultThickness: bar.dock.span.toNum().toDouble(),
            defaultBarHeights: inherited.barHeights,
            onResetBarHeights: () {
              previousBars = inherited.barHeights;
              return save(const {}, reset: WorkspacePreferenceReset.dimensions);
            },
            currentSizeClass: WorkspaceSizeClass.fromWidth(width),
            sideDockBlockedThrough: bar.allowsSideDock(width)
                ? null
                : bar.minWidthForSideDock,
            onPlacementChanged: (placement) => save({
              'dock': {
                if (placement != DockPlacement.hiddenDrawer)
                  'placement': placement.name,
                if (placement == DockPlacement.hiddenDrawer ||
                    !current.dockVisible)
                  'visible': placement != DockPlacement.hiddenDrawer,
              },
            }),
            onUseSafeAreaChanged: (value) => save({
              'controls': {'useSafeArea': value},
            }),
            onBarHeightsChanged: (bars) => save({
              if (bars.dockThickness != previousBars.dockThickness)
                'dock': {'thicknessDp': bars.dockThickness},
              'panelBars': {
                if (bars.titleBarHeight != previousBars.titleBarHeight)
                  'titleBarHeightDp': bars.titleBarHeight,
                if (bars.toolbarHeight != previousBars.toolbarHeight)
                  'toolbarHeightDp': bars.toolbarHeight,
                if (bars.titleFontSize != previousBars.titleFontSize)
                  'titleFontSizeSp': bars.titleFontSize,
              },
            }),
          );
        },
      ),
    ).whenComplete(() {
      _settingsOpen = false;
      final pending = _pendingDefaults;
      _pendingDefaults = null;
      if (mounted && pending != null && pending.$1 == _defaultsGeneration) {
        setState(() => _source = pending.$2);
      }
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final media = MediaQuery.of(context);
      final platform = Theme.of(context).platform;
      final displayFeatures = media.displayFeatures;
      final safe = media.padding;
      final keyboardInset = media.viewInsets.bottom;
      _defaults = (_source ?? const WorkspaceLayoutDefaults()).resolve(
        platform: platform,
        size: size,
        pixelRatio: media.devicePixelRatio,
        safeInsets: safe,
        displayFeatures: displayFeatures,
        user: widget.layoutPreferences,
      );
      final requested = _requested;
      final configured =
          _source != null ||
          widget.layoutPreferences != null ||
          const [
            'primaryMenu',
            'secondaryMenu',
            'fab',
          ].any(_preferences.overrides.containsKey);

      // Dialog routes live outside the embedded workspace's constraints.
      if (_settings.value != null && _settings.value != (size.width, _bar)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _settings.value = (size.width, _bar);
        });
      }

      final geometry = DockGeometry.calculate(
        bar: _bar,
        config: DockConfiguration(
          placement: requested.visiblePlacement,
          breakpointCompactToMedium: requested.breakpointCompactToMedium,
          itemPolicy: requested.itemPolicy ?? DockItemPolicy.unlimitedScrolling,
          fixedItemCount: requested.fixedItemCount,
        ),
        controlsConfig: WorkspaceControls(
          useSafeArea: requested.useSafeArea,
          autoHideOnKeyboard: requested.autoHideOnKeyboard,
        ),
        primaryMenu: configured ? requested.primaryMenu : null,
        secondaryMenu: configured ? requested.secondaryMenu : null,
        fab: configured ? requested.fab : null,
        availableSize: size,
        safeInsets: safe,
        textDirection: Directionality.of(context),
        targetPlatform: platform,
        barHeights: _measuredBars(context, requested.barHeights),
        keyboardInset: keyboardInset,
        gestureInsets: media.systemGestureInsets,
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
          requested: requested,
          preferences: _preferences,
          panelPreferences: _preferences.panels,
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
        buttonSettings: configured ? requested : null,
        controlBounds: geometry.controlBounds,
        safeInsets: safe,
        useSafeArea: requested.useSafeArea,
        onNavigationPressed: widget.onNavigationPressed,
        accountButton: widget.accountButton,
        onGlobalActionsPressed: widget.onGlobalActionsPressed,
        dockPlacement: geometry.resolvedPlacement.name,
        displayFeatures: displayFeatures,
        keyboardInset: keyboardInset,
        showFAB: widget.showFAB,
        fabBottomInset: widget.fabBottomInset,
      );
    },
  );
}
