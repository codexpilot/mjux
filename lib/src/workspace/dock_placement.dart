/// Dock placement and configuration for MJUX workspace navigation.
///
/// This module defines the placement modes, item policies, and configuration
/// structures for the workspace navigation dock.
library;

import 'package:flutter/foundation.dart';

import 'workspace_size_class.dart';

/// Placement modes for the workspace navigation dock.
///
/// The dock can appear as a left rail, right rail, bottom bar, or hidden drawer.
/// The `auto` mode selects between bottomBar and leftRail based on screen width.
enum DockPlacement {
  /// Automatically select placement based on width breakpoint.
  ///
  /// - Width < breakpoint (default 600dp): bottomBar
  /// - Width >= breakpoint: leftRail
  /// - Mirrors for RTL locales (leftRail becomes rightRail)
  auto,

  /// Fixed-width rail on the left edge, full height.
  leftRail,

  /// Fixed-width rail on the right edge, full height.
  rightRail,

  /// Fixed-height bar at the bottom edge, full width.
  bottomBar,

  /// Hidden drawer that overlays when opened, 0dp when closed.
  hiddenDrawer;

  bool get isSide => this == leftRail || this == rightRail;
}

/// Policy for how many destination items to display in the dock.
enum DockItemPolicy {
  /// Show a fixed number of items in the dock, overflow to drawer.
  ///
  /// Requires [DockConfiguration.fixedItemCount] to be set.
  /// Items beyond the fixed count appear only in the drawer.
  fixedCount,

  /// Show all authorized items with scrolling if needed.
  ///
  /// All destinations appear in the dock itself, scrollable if they
  /// exceed the available space.
  unlimitedScrolling,
}

/// Configuration for the workspace navigation dock.
///
/// Defines placement, item policy, breakpoints, and display preferences.
@immutable
class DockConfiguration {
  /// Creates a dock configuration.
  const DockConfiguration({
    this.placement = DockPlacement.auto,
    this.itemPolicy = DockItemPolicy.fixedCount,
    this.fixedItemCount = 3,
    this.breakpointCompactToMedium = kNativeWorkspaceBreakpoint,
  }) : assert(
         itemPolicy != DockItemPolicy.fixedCount || fixedItemCount != null,
         'fixedItemCount must be set when itemPolicy is fixedCount',
       );

  /// The dock placement mode.
  ///
  /// Use [DockPlacement.auto] to automatically switch based on screen width.
  final DockPlacement placement;

  /// How to handle destination items in the dock.
  final DockItemPolicy itemPolicy;

  /// Number of items to show in dock when [itemPolicy] is [DockItemPolicy.fixedCount].
  ///
  /// Must be non-null when itemPolicy is fixedCount.
  /// Items beyond this count appear only in the drawer.
  final int? fixedItemCount;

  /// Width breakpoint in dp for switching from compact to medium layout.
  ///
  /// Used by [DockPlacement.auto] to decide between bottomBar and rail.
  /// Default is 600.0dp (Material Design medium breakpoint).
  final double breakpointCompactToMedium;

  /// Creates a copy of this configuration with the given fields replaced.
  DockConfiguration copyWith({
    DockPlacement? placement,
    DockItemPolicy? itemPolicy,
    int? fixedItemCount,
    double? breakpointCompactToMedium,
  }) {
    return DockConfiguration(
      placement: placement ?? this.placement,
      itemPolicy: itemPolicy ?? this.itemPolicy,
      fixedItemCount: fixedItemCount ?? this.fixedItemCount,
      breakpointCompactToMedium:
          breakpointCompactToMedium ?? this.breakpointCompactToMedium,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DockConfiguration &&
          runtimeType == other.runtimeType &&
          placement == other.placement &&
          itemPolicy == other.itemPolicy &&
          fixedItemCount == other.fixedItemCount &&
          breakpointCompactToMedium == other.breakpointCompactToMedium;

  @override
  int get hashCode =>
      placement.hashCode ^
      itemPolicy.hashCode ^
      fixedItemCount.hashCode ^
      breakpointCompactToMedium.hashCode;

  @override
  String toString() =>
      'DockConfiguration('
      'placement: $placement, '
      'itemPolicy: $itemPolicy, '
      'fixedItemCount: $fixedItemCount, '
      'breakpoint: $breakpointCompactToMedium)';
}
