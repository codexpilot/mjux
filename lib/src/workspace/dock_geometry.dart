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
import 'workspace_layout_defaults.dart';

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
    this.panelInsets = EdgeInsets.zero,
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
  /// - bottomBar/hiddenDrawer: 0dp (full width available to surface)
  final double dockWidth;

  /// Height of the dock in dp.
  ///
  /// - bottomBar: configured dock span
  /// - leftRail/rightRail/hiddenDrawer: 0dp (full height available to surface)
  final double dockHeight;

  /// Usable surface area for workspace panels after dock and safe insets.
  ///
  /// This is the area where panels can render content.
  /// Excludes dock space and system safe areas (notches, hinges).
  /// Panels always stay inside the safe area regardless of control settings.
  final Rect surfaceBounds;

  /// Additional vertical clearance for the panel rows inside the Surface.
  /// Horizontal gesture bands constrain each row separately.
  final EdgeInsets panelInsets;

  /// Effective target boundary after safe area, gestures and keyboard.
  final Rect controlBounds;
  final WorkspaceButtonBounds? buttons;
  final double? titleFontSize;
  final double targetExtent;

  /// Leave room for one body target when a keyboard squeezes the panel.
  /// The outer viewport clips and scrolls the rows together in this case.
  double get panelContentHeight => math.max(
    surfaceBounds.height - panelInsets.vertical,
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

  /// Painted dock, including any noninteractive strip at its outer edge.
  final Rect dockBounds;

  /// The usable thickness excludes the system gesture strip.
  Rect get dockTargetBounds =>
      dockBounds.isEmpty ? Rect.zero : dockBounds.intersect(controlBounds);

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

  /// Resolve the edges independently. On iOS, a safe inset can be the only
  /// indication of a camera or system control. A reported cutout on one
  /// edge cannot establish clearance for a different edge.
  static EdgeInsets controlInsets({
    required Rect window,
    required EdgeInsets safe,
    required EdgeInsets gestures,
    required bool useSafeArea,
    required TargetPlatform? platform,
    required ObstacleGeometry hardware,
  }) {
    final protected = safe.deflateRect(window);
    double edge(double inset, double gesture, bool Function(Offset) onEdge) {
      if (useSafeArea) return math.max(inset, gesture);
      if (platform != TargetPlatform.iOS || inset <= gesture) return gesture;
      final known = hardware.obstacles.any(
        (obstacle) =>
            obstacle.type == ObstacleType.cutout &&
            window.contains(obstacle.bounds.center) &&
            onEdge(obstacle.bounds.center),
      );
      return known ? gesture : inset;
    }

    return EdgeInsets.fromLTRB(
      edge(safe.left, gestures.left, (p) => p.dx < protected.left),
      edge(safe.top, gestures.top, (p) => p.dy < protected.top),
      edge(safe.right, gestures.right, (p) => p.dx >= protected.right),
      edge(safe.bottom, gestures.bottom, (p) => p.dy >= protected.bottom),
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
    WorkspaceButtonSettings? primaryMenu,
    WorkspaceButtonSettings? secondaryMenu,
    WorkspaceButtonSettings? fab,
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
    final hardware = ObstacleGeometry.fromFeatures(
      displayFeatures: displayFeatures,
    );
    final controlBounds = inset(
      controlInsets(
        window: window,
        safe: safeInsets,
        gestures: gestureInsets,
        useSafeArea: controlsConfig.useSafeArea,
        platform: targetPlatform,
        hardware: hardware,
      ),
    );
    final hideControls = controlsConfig.autoHideOnKeyboard && keyboardInset > 0;
    final requested = _resolvePlacement(
      hideControls ? DockPlacement.hiddenDrawer : config.placement,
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
    final lane = switch (resolved) {
      DockPlacement.leftRail || DockPlacement.rightRail => Rect.fromLTWH(
        resolved == DockPlacement.leftRail
            ? controlBounds.left
            : controlBounds.right - dockWidth,
        controlBounds.top,
        dockWidth,
        controlBounds.height,
      ),
      DockPlacement.bottomBar => Rect.fromLTWH(
        controlBounds.left,
        controlBounds.bottom - dockHeight,
        controlBounds.width,
        dockHeight,
      ),
      DockPlacement.hiddenDrawer || DockPlacement.auto => Rect.zero,
    };

    // A gesture inset can leave a disconnected strip *inside* the safe
    // rectangle. Paint the dock through that strip but keep its targets
    // in the lane. A lane already outside the safe edge needs no expansion.
    final dock = switch (resolved) {
      DockPlacement.leftRail => Rect.fromLTRB(
        math.min(safeRect.left, lane.left),
        lane.top,
        lane.right,
        lane.bottom,
      ),
      DockPlacement.rightRail => Rect.fromLTRB(
        lane.left,
        lane.top,
        math.max(safeRect.right, lane.right),
        lane.bottom,
      ),
      DockPlacement.bottomBar => Rect.fromLTRB(
        lane.left,
        lane.top,
        lane.right,
        math.max(safeRect.bottom, lane.bottom),
      ),
      DockPlacement.hiddenDrawer || DockPlacement.auto => Rect.zero,
    };
    // The mounted renderer owns one active panel. Choose its largest
    // continuous viewport after charging only the actual dock intersection.
    Rect reserveDock(Rect region) {
      final overlap = region.intersect(dock);
      if (overlap.isEmpty) return region;
      return Rect.fromLTRB(
        resolved == DockPlacement.leftRail ? overlap.right : region.left,
        region.top,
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

    // Keep the body width. Only the row contents need horizontal gesture
    // clearance. A title target spans the entire row height, so move both
    // rows down together if the gesture area extends below the safe inset.
    final rowViewport = surface.intersect(controlBounds);
    final top = rowViewport.top.clamp(surface.top, surface.bottom);
    final minHeight = titleHeight + toolbarHeight + target;
    final panelInsets = EdgeInsets.only(
      top: top - surface.top,
      bottom: rowViewport.height < minHeight
          ? surface.bottom - rowViewport.bottom.clamp(top, surface.bottom)
          : 0,
    );
    // In a short viewport check the full band traversed during scrolling.
    final travel = math.max(
      0.0,
      minHeight - (surface.height - panelInsets.vertical),
    );
    Rect rowBand(double y, double height) => Rect.fromLTRB(
      rowViewport.left,
      y - travel,
      rowViewport.right,
      y + height,
    ).intersect(rowViewport);
    final titleBand = rowBand(top, titleHeight);
    final toolbarBand = rowBand(top + titleHeight, toolbarHeight);
    final dockAxis = resolved.isSide ? Axis.vertical : Axis.horizontal;

    WorkspaceButtonBounds place(ObstacleGeometry exclusions) {
      if (hideControls) return (menu: Rect.zero, account: Rect.zero, fab: null);
      return resolveButtons(
        bounds: controlBounds,
        hardware: exclusions,
        dock: dock,
        showFAB: showFAB,
        target: target,
        primaryMenu: primaryMenu,
        secondaryMenu: secondaryMenu,
        fab: fab,
        requireMenu: resolved == DockPlacement.hiddenDrawer,
      );
    }

    // Rows are checked independently. Refit controls only if an otherwise
    // usable row would lose its last full target.
    final rows = [
      (lane, dockAxis),
      (titleBand, Axis.horizontal),
      (toolbarBand, Axis.horizontal),
    ];
    List<List<Rect>> measure(WorkspaceButtonBounds positions) {
      final obstacles = hardware.withButtons([
        if (!positions.menu.isEmpty) positions.menu,
        if (!positions.account.isEmpty) positions.account,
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
        (!lane.isEmpty && measured.first.isEmpty)) {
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
      if ((buttons.menu.isEmpty || !candidate.menu.isEmpty) &&
          (buttons.account.isEmpty || !candidate.account.isEmpty) &&
          (buttons.fab == null || candidate.fab != null)) {
        buttons = candidate;
        measured = measure(buttons);
      }
    }

    final [dockSections, titleGaps, toolbarGaps] = measured;
    List<Rect> restoreRow(List<Rect> gaps, double top, double height) => [
      for (final gap in gaps) Rect.fromLTWH(gap.left, top, gap.width, height),
    ];
    final titleSections = restoreRow(titleGaps, top, titleHeight);
    final toolbarSections = restoreRow(
      toolbarGaps,
      top + titleHeight,
      toolbarHeight,
    );

    return DockGeometry(
      resolvedPlacement: resolved,
      dockWidth: dockWidth,
      dockHeight: dockHeight,
      surfaceBounds: surface,
      panelInsets: panelInsets,
      controlBounds: controlBounds,
      buttons: buttons,
      targetExtent: target,
      cornerReservations: titleSections.isEmpty
          ? EdgeInsets.zero
          : EdgeInsets.only(
              left: titleSections.first.left - surface.left,
              right: surface.right - titleSections.last.right,
            ),
      bodyOrigin: Offset(surface.left, top + titleHeight + toolbarHeight),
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
    double target = 48,
    WorkspaceButtonSettings? primaryMenu,
    WorkspaceButtonSettings? secondaryMenu,
    WorkspaceButtonSettings? fab,
    bool requireMenu = false,
  }) {
    // Preserve the original corner slots for unconfigured hosts.
    final slot = math.min(kCornerReservation, bounds.shortestSide);
    Rect? fit(
      WorkspaceButtonSettings? button,
      ObstacleGeometry occupied,
      Rect fallback, {
      bool forceVisible = false,
    }) {
      if (button == null) return occupied.fit(fallback, bounds);
      if (!forceVisible && !button.visible) return null;
      Rect? place(double extent) =>
          occupied.fit(button.position.target(bounds, extent), bounds);
      return place(math.max(button.sizeDp, target)) ??
          (button.sizeDp > target ? place(target) : null);
    }

    final menu =
        fit(
          primaryMenu,
          hardware,
          bounds.topLeft & Size.square(slot),
          forceVisible: requireMenu,
        ) ??
        Rect.zero;
    final withMenu = hardware.withButtons([if (!menu.isEmpty) menu]);
    final account =
        fit(
          secondaryMenu,
          withMenu,
          (bounds.topRight - Offset(slot, 0)) & Size.square(slot),
        ) ??
        Rect.zero;
    Rect? action;
    if (showFAB) {
      const margin = 16.0;
      final fallback =
          (bounds.bottomRight - const Offset(72, 72)) & const Size.square(56);
      final occupied = withMenu.withButtons([if (!account.isEmpty) account]);
      // Prefer clearance from the dock, then let the dock split around
      // the button if a short window leaves no other option.
      if (!dock.isEmpty) {
        action = fit(
          fab,
          occupied.withButtons([dock.inflate(margin)]),
          fallback,
        );
      }
      action ??= fit(fab, occupied, fallback);
    }
    return (menu: menu, account: account, fab: action);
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
          panelInsets == other.panelInsets &&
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
      panelInsets.hashCode ^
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
