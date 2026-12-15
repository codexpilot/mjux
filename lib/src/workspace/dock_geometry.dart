/// Geometry calculations for MJUX workspace dock and surface bounds.
///
/// This module calculates the dock dimensions, usable surface area, and
/// corner reservations for universal buttons based on dock placement.
library;

import 'dart:math' as math;
import 'dart:ui' as ui show DisplayFeature;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:jcore/jux.dart' show WorkspaceBar;

import 'dock_placement.dart';
import 'obstacle_geometry.dart';

/// Standard dock dimension in density-independent pixels.
///
/// Used for rail width and bottom bar height.
double get kDockSize => DockGeometry.defaultBar.dock.span.toNum().toDouble();

/// Defaults for hosts without measured controls.
const double kPanelBarHeight = 50;
const double kCornerReservation = 50;

double minimumWorkspaceTarget(TargetPlatform? platform) => switch (platform) {
  TargetPlatform.iOS || TargetPlatform.macOS => 44.0,
  _ => 48.0,
};

typedef WorkspaceButtonBounds = ({Rect menu, Rect account, Rect? fab});

/// One layout in logical window coordinates, shared by the shell and panels.
@immutable
class DockGeometry {
  static final defaultBar = WorkspaceBar();

  /// Creates dock geometry with calculated values.
  const DockGeometry({
    required this.resolvedPlacement,
    required this.dockWidth,
    required this.dockHeight,
    required this.surfaceBounds,
    required this.controlBounds,
    required this.cornerReservations,
    required this.bodyOrigin,
    required this.titleBarHeight,
    required this.toolbarHeight,
    required this.dockBounds,
    required this.dockUsableSections,
    required this.titleUsableSections,
    required this.toolbarUsableSections,
    this.buttons,
    this.titleFontSize,
    this.targetExtent = 48,
  });

  /// The resolved dock placement after auto-resolution.
  ///
  /// If input was [DockPlacement.auto], this contains the actual placement
  /// chosen based on screen width and text direction.
  final DockPlacement resolvedPlacement;

  /// Width of the dock in dp.
  ///
  /// - leftRail/rightRail: configured dock span
  /// - topBar/bottomBar/hiddenDrawer: 0dp (full width available to surface)
  final double dockWidth;

  /// Height of the dock in dp.
  ///
  /// - topBar/bottomBar: configured dock span
  /// - leftRail/rightRail/hiddenDrawer: 0dp (full height available to surface)
  final double dockHeight;

  /// Usable surface area for workspace panels after dock and safe insets.
  ///
  /// This is the area where panels can render content.
  /// Excludes dock space and system safe areas (notches, hinges).
  /// Panels always stay inside the safe area regardless of control settings.
  final Rect surfaceBounds;

  /// Control boundary for dock and buttons.
  ///
  /// When useSafeArea=true, this is the safe rectangle.
  /// When useSafeArea=false, this is the full window.
  /// Used for positioning dock, navigation button, account button, and FAB.
  final Rect controlBounds;
  final WorkspaceButtonBounds? buttons;
  final double? titleFontSize;
  final double targetExtent;

  /// Leave room for one body target when a keyboard squeezes the panel.
  /// The outer viewport clips and scrolls the rows together in this case.
  double get panelContentHeight => math.max(
    surfaceBounds.height,
    titleBarHeight + toolbarHeight + targetExtent,
  );

  /// Edge insets for panel header corner reservations.
  ///
  /// Panels must reserve these edge zones for universal buttons:
  /// - top-left: Navigation button
  /// - top-right: Account button
  ///
  /// The usable intervals also account for partial overlaps and cutouts.
  final EdgeInsets cornerReservations;

  /// Origin point where panel body content starts.
  ///
  /// This is the top-left corner of the scrollable viewport, after
  /// accounting for the title bar and toolbar heights.
  final Offset bodyOrigin;

  /// Height of the panel title bar in dp.
  ///
  /// Used by dock rendering to avoid corner button zones.
  final double titleBarHeight;

  /// Height of the panel toolbar in dp.
  ///
  /// Used by panel rendering for command row layout.
  final double toolbarHeight;

  /// Absolute dock bounds in window coordinates.
  ///
  /// This is the actual rectangle where the dock should be rendered.
  /// For useSafeArea=true, dock is positioned relative to safe rectangle.
  /// For useSafeArea=false, dock is positioned relative to window edges.
  final Rect dockBounds;

  /// Usable sections within the dock row that avoid obstacles.
  ///
  /// For horizontal docks with cutouts/hinges, this returns multiple rectangles
  /// representing the gaps between obstacles where dock items can be placed.
  /// For vertical docks, returns sections along the y-axis.
  /// For docks with no obstacles, returns a single section covering the entire dock.
  final List<Rect> dockUsableSections;

  /// Usable sections within the title bar row that avoid obstacles.
  ///
  /// Returns rectangles where title content can be placed without overlapping
  /// cutouts, hinges, or other obstacles.
  final List<Rect> titleUsableSections;

  /// Usable sections within the toolbar row that avoid obstacles.
  ///
  /// Returns rectangles where toolbar buttons can be placed without overlapping
  /// cutouts, hinges, or other obstacles.
  final List<Rect> toolbarUsableSections;

  /// Header space left clear for the floating navigation and account buttons.
  static EdgeInsets headerInsets(
    DockPlacement placement, {
    double? railWidth,
    double cornerReservation = kCornerReservation,
  }) {
    if (placement == DockPlacement.auto) {
      throw ArgumentError('Resolve automatic placement first.');
    }

    // Both corner controls are above the title row.
    if (placement == DockPlacement.topBar) {
      return EdgeInsets.zero;
    }

    // The portion behind a rail has already been reserved by the workspace.
    final effectiveRailWidth = railWidth ?? kDockSize;
    final uncovered = (cornerReservation - effectiveRailWidth).clamp(
      0.0,
      cornerReservation,
    );
    return EdgeInsets.only(
      left: placement == DockPlacement.leftRail ? uncovered : cornerReservation,
      right: placement == DockPlacement.rightRail
          ? uncovered
          : cornerReservation,
    );
  }

  /// Calculates dock geometry for the given configuration and constraints.
  ///
  /// - [config]: Dock configuration with placement and policies
  /// - [availableSize]: Total screen size before any insets
  /// - [safeInsets]: System safe area insets (notches, status bar, home indicator)
  /// - [textDirection]: Current text direction for RTL mirroring
  /// - [barHeights]: Independent bar heights (dock, title, toolbar)
  /// - [controlsConfig]: Control placement settings (safe area, keyboard)
  /// - [displayFeatures]: Display features (cutouts, hinges) for obstacle avoidance
  /// - [bar]: Optional workspace bar rules (defaults to standard JCore bar)
  /// - [targetPlatform]: Target platform for enforcing minimum touch targets
  factory DockGeometry.calculate({
    required DockConfiguration config,
    required Size availableSize,
    required EdgeInsets safeInsets,
    required TextDirection textDirection,
    BarHeights barHeights = const BarHeights(),
    WorkspaceControls controlsConfig = const WorkspaceControls(),
    List<ui.DisplayFeature> displayFeatures = const [],
    WorkspaceBar? bar,
    TargetPlatform? targetPlatform,
    double keyboardInset = 0,
    EdgeInsets gestureInsets = EdgeInsets.zero,
    bool showFAB = true,
  }) {
    final rules = bar ?? defaultBar;
    final window = Offset.zero & availableSize;
    final keyboardTop = (window.bottom - keyboardInset).clamp(
      0.0,
      window.bottom,
    );
    // Safe and keyboard insets can occupy the same band.
    Rect inset(EdgeInsets padding) {
      final left = padding.left.clamp(0.0, window.right);
      final top = padding.top.clamp(0.0, keyboardTop);
      return Rect.fromLTRB(
        left,
        top,
        (window.right - padding.right).clamp(left, window.right),
        (window.bottom - padding.bottom).clamp(top, keyboardTop),
      );
    }

    final safeRect = inset(safeInsets);
    final limits = controlsConfig.useSafeArea ? safeInsets : EdgeInsets.zero;
    final controlBounds = inset(
      EdgeInsets.fromLTRB(
        math.max(limits.left, gestureInsets.left),
        math.max(limits.top, gestureInsets.top),
        math.max(limits.right, gestureInsets.right),
        math.max(limits.bottom, gestureInsets.bottom),
      ),
    );
    final requested = _resolvePlacement(
      config.placement,
      availableSize.width,
      config.breakpointCompactToMedium,
      textDirection,
    );
    final resolved =
        requested.isSide && !rules.allowsSideDock(availableSize.width)
        ? DockPlacement.bottomBar
        : requested;

    final target = minimumWorkspaceTarget(targetPlatform);
    final minimum = targetPlatform == null ? 0.0 : target;
    final thickness = math.max(
      minimum,
      barHeights.dockThickness ?? rules.dock.span.toNum().toDouble(),
    );
    final titleHeight = math.max(minimum, barHeights.titleBarHeight);
    final toolbarHeight = math.max(minimum, barHeights.toolbarHeight);
    final dockWidth = resolved.isSide
        ? math.min(thickness, controlBounds.width)
        : 0.0;
    final dockHeight = resolved.isHorizontal
        ? math.min(thickness, controlBounds.height)
        : 0.0;
    final dock = switch (resolved) {
      DockPlacement.leftRail || DockPlacement.rightRail => Rect.fromLTWH(
        resolved == DockPlacement.leftRail
            ? controlBounds.left
            : controlBounds.right - dockWidth,
        controlBounds.top,
        dockWidth,
        controlBounds.height,
      ),
      DockPlacement.topBar || DockPlacement.bottomBar => Rect.fromLTWH(
        controlBounds.left,
        resolved == DockPlacement.topBar
            ? controlBounds.top
            : controlBounds.bottom - dockHeight,
        controlBounds.width,
        dockHeight,
      ),
      DockPlacement.hiddenDrawer || DockPlacement.auto => Rect.zero,
    };

    final hardware = ObstacleGeometry.fromFeatures(
      displayFeatures: displayFeatures,
    );
    // The mounted renderer owns one active panel. Choose its largest
    // continuous viewport after charging only the actual dock intersection.
    Rect reserveDock(Rect region) {
      final overlap = region.intersect(dock);
      if (overlap.isEmpty) return region;
      return Rect.fromLTRB(
        resolved == DockPlacement.leftRail ? overlap.right : region.left,
        resolved == DockPlacement.topBar ? overlap.bottom : region.top,
        resolved == DockPlacement.rightRail ? overlap.left : region.right,
        resolved == DockPlacement.bottomBar ? overlap.top : region.bottom,
      );
    }

    final regions = hardware.continuousRegions(safeRect).map(reserveDock);
    final surface = regions.isEmpty
        ? Rect.zero
        : regions.reduce(
            (a, b) => a.width * a.height >= b.width * b.height ? a : b,
          );

    // In a short, scrolling viewport a row can pass behind buttons above
    // its initial position. Check the band it crosses within the viewport.
    final travel = math.max(
      0.0,
      titleHeight + toolbarHeight + target - surface.height,
    );
    Rect rowBand(double top, double height) => Rect.fromLTRB(
      surface.left,
      top - travel,
      surface.right,
      top + height,
    ).intersect(surface);
    final titleBand = rowBand(surface.top, titleHeight);
    final toolbarBand = rowBand(surface.top + titleHeight, toolbarHeight);
    final dockAxis = resolved.isSide ? Axis.vertical : Axis.horizontal;

    WorkspaceButtonBounds place(ObstacleGeometry exclusions) => resolveButtons(
      bounds: controlBounds,
      hardware: exclusions,
      dock: dock,
      showFAB: showFAB,
    );
    // Rows are checked independently. Refit controls only if an otherwise
    // usable row would lose its last full target.
    final rows = [
      (dock, dockAxis),
      (titleBand, Axis.horizontal),
      (toolbarBand, Axis.horizontal),
    ];
    List<List<Rect>> measure(WorkspaceButtonBounds positions) {
      final obstacles = hardware.withButtons([
        positions.menu,
        positions.account,
        ?positions.fab,
      ]);
      return [
        for (final (row, axis) in rows)
          obstacles.calculateUsableSections(
            row: row,
            axis: axis,
            minSectionWidth: target,
          ),
      ];
    }

    var buttons = place(hardware);
    var measured = measure(buttons);
    if (measured[1].isEmpty ||
        measured[2].isEmpty ||
        (!dock.isEmpty && measured.first.isEmpty)) {
      final reserved = <Rect>[];
      for (final (i, (row, axis)) in rows.indexed) {
        if (row.isEmpty) continue;
        final available = measured[i].isNotEmpty
            ? measured[i]
            : hardware.calculateUsableSections(
                row: row,
                axis: axis,
                minSectionWidth: target,
              );
        if (available.isEmpty) continue;
        if (axis == Axis.vertical) {
          final gap = available.first;
          reserved.add(Rect.fromLTWH(gap.left, gap.top, gap.width, target));
        } else {
          final rtl = textDirection == TextDirection.rtl;
          final gap = rtl ? available.first : available.last;
          reserved.add(
            Rect.fromLTWH(
              rtl ? gap.left : gap.right - target,
              gap.top,
              target,
              gap.height,
            ),
          );
        }
      }
      final candidate = place(hardware.withButtons(reserved));
      if (!candidate.menu.isEmpty &&
          !candidate.account.isEmpty &&
          (buttons.fab == null || candidate.fab != null)) {
        buttons = candidate;
        measured = measure(buttons);
      }
    }

    final [dockSections, titleGaps, toolbarGaps] = measured;
    List<Rect> restoreRow(List<Rect> gaps, double top, double height) => [
      for (final gap in gaps) Rect.fromLTWH(gap.left, top, gap.width, height),
    ];
    final titleSections = restoreRow(titleGaps, surface.top, titleHeight);
    final toolbarSections = restoreRow(
      toolbarGaps,
      surface.top + titleHeight,
      toolbarHeight,
    );

    return DockGeometry(
      resolvedPlacement: resolved,
      dockWidth: dockWidth,
      dockHeight: dockHeight,
      surfaceBounds: surface,
      controlBounds: controlBounds,
      buttons: buttons,
      targetExtent: target,
      cornerReservations: titleSections.isEmpty
          ? EdgeInsets.zero
          : EdgeInsets.only(
              left: titleSections.first.left - surface.left,
              right: surface.right - titleSections.last.right,
            ),
      bodyOrigin: Offset(
        surface.left,
        surface.top + titleHeight + toolbarHeight,
      ),
      titleBarHeight: titleHeight,
      toolbarHeight: toolbarHeight,
      titleFontSize: barHeights.titleFontSize,
      dockBounds: dock,
      dockUsableSections: dockSections,
      titleUsableSections: titleSections,
      toolbarUsableSections: toolbarSections,
    );
  }

  /// Resolve the same complete hit regions for rendering and row exclusions.
  static WorkspaceButtonBounds resolveButtons({
    required Rect bounds,
    required ObstacleGeometry hardware,
    required bool showFAB,
    Rect dock = Rect.zero,
  }) {
    final menuSlot = math.min(kCornerReservation, bounds.shortestSide);
    final size = Size.square(menuSlot);
    final menu = hardware.fit(bounds.topLeft & size, bounds) ?? Rect.zero;
    final withMenu = hardware.withButtons([menu]);
    final account =
        withMenu.fit((bounds.topRight - Offset(menuSlot, 0)) & size, bounds) ??
        Rect.zero;
    Rect? fab;
    if (showFAB) {
      // Keep the requested margin from the window (or safe area) and
      // prefer a clear corner beside the dock. The surface stays protected.
      const extent = 56.0;
      const margin = 16.0;
      final desired =
          (bounds.bottomRight -
              const Offset(extent + margin, extent + margin)) &
          const Size.square(extent);
      final occupied = withMenu.withButtons([account]);
      fab =
          occupied
              .withButtons([if (!dock.isEmpty) dock.inflate(margin)])
              .fit(desired, bounds) ??
          occupied.fit(desired, bounds);
    }
    return (menu: menu, account: account, fab: fab);
  }

  /// Resolves auto placement to a concrete placement mode.
  ///
  /// - Width < breakpoint: bottomBar
  /// - Width >= breakpoint: leftRail (or rightRail for RTL)
  static DockPlacement _resolvePlacement(
    DockPlacement preference,
    double width,
    double breakpoint,
    TextDirection textDirection,
  ) {
    if (preference != DockPlacement.auto) {
      return preference;
    }

    // Auto mode: choose based on width
    if (width < breakpoint) {
      return DockPlacement.bottomBar;
    } else {
      // Mirror for RTL
      return textDirection == TextDirection.rtl
          ? DockPlacement.rightRail
          : DockPlacement.leftRail;
    }
  }

  /// Gets the dock bounds in absolute window coordinates.
  ///
  /// Returns the pre-calculated rectangle where the dock should be rendered.
  /// This rectangle was calculated during DockGeometry.calculate() based on
  /// the control boundary (safe area if useSafeArea=true, window if false).
  Rect getDockBounds() => dockBounds;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DockGeometry &&
          runtimeType == other.runtimeType &&
          resolvedPlacement == other.resolvedPlacement &&
          dockWidth == other.dockWidth &&
          dockHeight == other.dockHeight &&
          surfaceBounds == other.surfaceBounds &&
          controlBounds == other.controlBounds &&
          buttons == other.buttons &&
          targetExtent == other.targetExtent &&
          titleFontSize == other.titleFontSize &&
          cornerReservations == other.cornerReservations &&
          bodyOrigin == other.bodyOrigin &&
          titleBarHeight == other.titleBarHeight &&
          toolbarHeight == other.toolbarHeight &&
          dockBounds == other.dockBounds &&
          listEquals(dockUsableSections, other.dockUsableSections) &&
          listEquals(titleUsableSections, other.titleUsableSections) &&
          listEquals(toolbarUsableSections, other.toolbarUsableSections);

  @override
  int get hashCode =>
      resolvedPlacement.hashCode ^
      dockWidth.hashCode ^
      dockHeight.hashCode ^
      surfaceBounds.hashCode ^
      controlBounds.hashCode ^
      buttons.hashCode ^
      targetExtent.hashCode ^
      titleFontSize.hashCode ^
      cornerReservations.hashCode ^
      bodyOrigin.hashCode ^
      titleBarHeight.hashCode ^
      toolbarHeight.hashCode ^
      dockBounds.hashCode ^
      Object.hashAll(dockUsableSections) ^
      Object.hashAll(titleUsableSections) ^
      Object.hashAll(toolbarUsableSections);

  @override
  String toString() =>
      'DockGeometry('
      'placement: $resolvedPlacement, '
      'dockSize: ${dockWidth}x$dockHeight, '
      'surface: $surfaceBounds, '
      'controls: $controlBounds, '
      'body: $bodyOrigin, '
      'bars: $titleBarHeight/$toolbarHeight, '
      'dock: $dockBounds, '
      'corners: $cornerReservations)';
}
