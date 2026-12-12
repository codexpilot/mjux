/// Geometry calculations for MJUX workspace dock and surface bounds.
///
/// This module calculates the dock dimensions, usable surface area, and
/// corner reservations for universal buttons based on dock placement.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'dock_placement.dart';

/// Standard dock dimension in density-independent pixels.
///
/// Used for rail width and bottom bar height.
const double kDockSize = 64.0;

/// Corner reservation for universal buttons in density-independent pixels.
///
/// Each universal button (Navigation, Account) requires a 64dp zone.
const double kCornerReservation = 64.0;

/// Calculated geometry for the workspace dock and surface bounds.
///
/// This class contains all layout information needed to position the dock,
/// universal buttons, and workspace panels.
@immutable
class DockGeometry {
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
  /// - leftRail/rightRail: 64dp
  /// - bottomBar/hiddenDrawer: 0dp (full width available to surface)
  final double dockWidth;

  /// Height of the dock in dp.
  ///
  /// - bottomBar: 64dp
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
  /// The reserved zones are 64dp wide from the respective edges.
  final EdgeInsets cornerReservations;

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
  }) {
    // Resolve placement if auto
    final resolved = _resolvePlacement(
      config.placement,
      availableSize.width,
      config.breakpointCompactToMedium,
      textDirection,
    );

    // Calculate dimensions based on resolved placement
    double dockWidth = 0.0;
    double dockHeight = 0.0;
    EdgeInsets cornerReservations = EdgeInsets.zero;

    switch (resolved) {
      case DockPlacement.leftRail:
        dockWidth = kDockSize;
        dockHeight = 0.0;
        // Panel headers must reserve right corner for Account button
        cornerReservations = const EdgeInsets.only(right: kCornerReservation);
        break;

      case DockPlacement.rightRail:
        dockWidth = kDockSize;
        dockHeight = 0.0;
        // Panel headers must reserve left corner for Navigation button
        cornerReservations = const EdgeInsets.only(left: kCornerReservation);
        break;

      case DockPlacement.bottomBar:
        dockWidth = 0.0;
        dockHeight = kDockSize;
        // Panel headers must reserve both corners
        cornerReservations = const EdgeInsets.symmetric(
          horizontal: kCornerReservation,
        );
        break;

      case DockPlacement.hiddenDrawer:
        dockWidth = 0.0;
        dockHeight = 0.0;
        // Panel headers must reserve both corners
        cornerReservations = const EdgeInsets.symmetric(
          horizontal: kCornerReservation,
        );
        break;

      case DockPlacement.auto:
        // Should never reach here after resolution
        throw StateError('DockPlacement.auto must be resolved before geometry calculation');
    }

    // Calculate surface bounds
    // Left rail pushes surface to the right; other placements don't affect left position
    final surfaceLeft = resolved == DockPlacement.leftRail
        ? safeInsets.left + kDockSize
        : safeInsets.left;
    final surfaceTop = safeInsets.top;
    final surfaceWidth = availableSize.width - safeInsets.horizontal - dockWidth;
    final surfaceHeight = availableSize.height - safeInsets.vertical - dockHeight;

    final surfaceBounds = Rect.fromLTWH(
      surfaceLeft,
      surfaceTop,
      surfaceWidth,
      surfaceHeight,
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
    switch (resolvedPlacement) {
      case DockPlacement.leftRail:
        return Rect.fromLTWH(
          safeInsets.left,
          safeInsets.top,
          kDockSize,
          availableSize.height - safeInsets.vertical,
        );

      case DockPlacement.rightRail:
        return Rect.fromLTWH(
          availableSize.width - kDockSize - safeInsets.right,
          safeInsets.top,
          kDockSize,
          availableSize.height - safeInsets.vertical,
        );

      case DockPlacement.bottomBar:
        return Rect.fromLTWH(
          safeInsets.left,
          availableSize.height - kDockSize - safeInsets.bottom,
          availableSize.width - safeInsets.horizontal,
          kDockSize,
        );

      case DockPlacement.hiddenDrawer:
        return Rect.zero; // No space when closed

      case DockPlacement.auto:
        throw StateError('Cannot get bounds for unresolved auto placement');
    }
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
  String toString() => 'DockGeometry('
      'placement: $resolvedPlacement, '
      'dockSize: ${dockWidth}x$dockHeight, '
      'surface: $surfaceBounds, '
      'corners: $cornerReservations)';
}
