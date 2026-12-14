/// Geometry calculations for MJUX workspace dock and surface bounds.
///
/// This module calculates the dock dimensions, usable surface area, and
/// corner reservations for universal buttons based on dock placement.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:jcore/jux.dart' show WorkspaceBar;

import 'dock_placement.dart';

/// Standard dock dimension in density-independent pixels.
///
/// Used for rail width and bottom bar height.
double get kDockSize => DockGeometry.defaultBar.dock.span.toNum().toDouble();

/// Fixed height of both the Panel title and command rows.
const double kPanelBarHeight = 50.0;

/// Corner reservation for universal buttons in density-independent pixels.
///
/// Each universal button (Navigation, Account) requires a 50dp zone.
const double kCornerReservation = kPanelBarHeight;

/// Calculated geometry for the workspace dock and surface bounds.
///
/// This class contains all layout information needed to position the dock,
/// universal buttons, and workspace panels.
@immutable
class DockGeometry {
  static final defaultBar = WorkspaceBar();

  /// Creates dock geometry with calculated values.
  const DockGeometry({
    required this.resolvedPlacement,
    required this.dockWidth,
    required this.dockHeight,
    required this.surfaceBounds,
    required this.cornerReservations,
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
  final Rect surfaceBounds;

  /// Edge insets for panel header corner reservations.
  ///
  /// Panels must reserve these edge zones for universal buttons:
  /// - top-left: Navigation button
  /// - top-right: Account button
  ///
  /// The reserved zones are 50dp wide from the respective edges.
  final EdgeInsets cornerReservations;

  /// Header space left clear for the floating navigation and account buttons.
  static EdgeInsets headerInsets(DockPlacement placement, {double? railWidth}) {
    if (placement == DockPlacement.auto) {
      throw ArgumentError('Resolve automatic placement first.');
    }
    // The portion behind a rail has already been reserved by the workspace.
    final uncovered = (kCornerReservation - (railWidth ?? kDockSize)).clamp(
      0.0,
      kCornerReservation,
    );
    return EdgeInsets.only(
      left: placement == DockPlacement.leftRail
          ? uncovered
          : kCornerReservation,
      right: placement == DockPlacement.rightRail
          ? uncovered
          : kCornerReservation,
    );
  }

  /// Calculates dock geometry for the given configuration and constraints.
  ///
  /// - [config]: Dock configuration with placement and policies
  /// - [availableSize]: Total screen size before any insets
  /// - [safeInsets]: System safe area insets (notches, status bar, home indicator)
  /// - [textDirection]: Current text direction for RTL mirroring
  /// - [hingeGeometry]: Optional hinge bounds for foldable devices
  factory DockGeometry.calculate({
    required DockConfiguration config,
    required Size availableSize,
    required EdgeInsets safeInsets,
    required TextDirection textDirection,
    Size? hingeGeometry,
    WorkspaceBar? bar,
  }) {
    final rules = bar ?? defaultBar;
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
    final thickness = rules.dock.span.toNum().toDouble();
    final usable = const BoxConstraints().constrain(
      safeInsets.deflateSize(availableSize),
    );
    final dockWidth = resolved.isSide
        ? thickness.clamp(0.0, usable.width)
        : 0.0;
    final dockHeight = resolved == DockPlacement.bottomBar
        ? thickness.clamp(0.0, usable.height)
        : 0.0;
    final cornerReservations = headerInsets(resolved, railWidth: dockWidth);
    final surfaceBounds = Rect.fromLTWH(
      safeInsets.left + (resolved == DockPlacement.leftRail ? dockWidth : 0.0),
      safeInsets.top,
      usable.width - dockWidth,
      usable.height - dockHeight,
    );

    return DockGeometry(
      resolvedPlacement: resolved,
      dockWidth: dockWidth,
      dockHeight: dockHeight,
      surfaceBounds: surfaceBounds,
      cornerReservations: cornerReservations,
    );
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

  /// Gets the dock bounds relative to the available size.
  ///
  /// Returns the actual rectangle occupied by the dock widget.
  Rect getDockBounds(Size availableSize, EdgeInsets safeInsets) {
    final usable = const BoxConstraints().constrain(
      safeInsets.deflateSize(availableSize),
    );
    return switch (resolvedPlacement) {
      DockPlacement.leftRail || DockPlacement.rightRail => Rect.fromLTWH(
        safeInsets.left +
            (resolvedPlacement == DockPlacement.rightRail
                ? usable.width - dockWidth
                : 0),
        safeInsets.top,
        dockWidth,
        usable.height,
      ),
      DockPlacement.bottomBar => Rect.fromLTWH(
        safeInsets.left,
        safeInsets.top + usable.height - dockHeight,
        usable.width,
        dockHeight,
      ),
      DockPlacement.hiddenDrawer => Rect.zero,
      DockPlacement.auto => throw StateError(
        'Cannot get bounds for unresolved auto placement',
      ),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DockGeometry &&
          runtimeType == other.runtimeType &&
          resolvedPlacement == other.resolvedPlacement &&
          dockWidth == other.dockWidth &&
          dockHeight == other.dockHeight &&
          surfaceBounds == other.surfaceBounds &&
          cornerReservations == other.cornerReservations;

  @override
  int get hashCode =>
      resolvedPlacement.hashCode ^
      dockWidth.hashCode ^
      dockHeight.hashCode ^
      surfaceBounds.hashCode ^
      cornerReservations.hashCode;

  @override
  String toString() =>
      'DockGeometry('
      'placement: $resolvedPlacement, '
      'dockSize: ${dockWidth}x$dockHeight, '
      'surface: $surfaceBounds, '
      'corners: $cornerReservations)';
}
