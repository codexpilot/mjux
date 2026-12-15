/// Dock placement and configuration for MJUX workspace navigation.
///
/// This module defines the placement modes, item policies, and configuration
/// structures for the workspace navigation dock.
library;

import 'package:flutter/foundation.dart';

import 'workspace_size_class.dart';

/// Placement modes for the workspace navigation dock.
///
/// The dock can appear as a rail on any edge, a horizontal bar, or hidden drawer.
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

  /// Fixed-height bar at the top edge, full width.
  topBar,

  /// Fixed-width rail on the right edge, full height.
  rightRail,

  /// Fixed-height bar at the bottom edge, full width.
  bottomBar,

  /// Hidden drawer that overlays when opened, 0dp when closed.
  hiddenDrawer;

  bool get isSide => this == leftRail || this == rightRail;
  bool get isHorizontal => this == topBar || this == bottomBar;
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

/// Independent bar heights for workspace layout.
///
/// Separates dock thickness, panel title height, and toolbar height
/// to support platform-specific sizing and user preferences.
@immutable
class BarHeights {
  /// Creates bar height configuration.
  const BarHeights({
    this.dockThickness,
    this.titleBarHeight = 50.0,
    this.toolbarHeight = 50.0,
    this.titleFontSize,
  });

  /// Thickness of the navigation dock in dp (rail width or bar height).
  ///
  /// If null, uses the thickness from the WorkspaceBar's dock.span.
  /// This provides backward compatibility with existing configurations.
  final double? dockThickness;

  /// Height of the panel title bar in dp.
  final double titleBarHeight;

  /// Height of the panel toolbar (command row) in dp.
  final double toolbarHeight;

  /// Font size for panel title text in sp.
  ///
  /// If null, uses the theme's default title style.
  final double? titleFontSize;

  BarHeights copyWith({
    double? dockThickness,
    double? titleBarHeight,
    double? toolbarHeight,
    double? titleFontSize,
  }) {
    return BarHeights(
      dockThickness: dockThickness ?? this.dockThickness,
      titleBarHeight: titleBarHeight ?? this.titleBarHeight,
      toolbarHeight: toolbarHeight ?? this.toolbarHeight,
      titleFontSize: titleFontSize ?? this.titleFontSize,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BarHeights &&
          runtimeType == other.runtimeType &&
          dockThickness == other.dockThickness &&
          titleBarHeight == other.titleBarHeight &&
          toolbarHeight == other.toolbarHeight &&
          titleFontSize == other.titleFontSize;

  @override
  int get hashCode =>
      dockThickness.hashCode ^
      titleBarHeight.hashCode ^
      toolbarHeight.hashCode ^
      titleFontSize.hashCode;
}

/// Workspace control placement and behavior configuration.
///
/// Controls how the dock and three buttons (primary menu, secondary menu, FAB)
/// interact with the safe area and keyboard.
@immutable
class WorkspaceControls {
  /// Creates workspace controls configuration.
  const WorkspaceControls({
    this.useSafeArea = true,
    this.autoHideOnKeyboard = false,
  });

  /// Whether to constrain dock and buttons to the safe area.
  ///
  /// When true (default), dock and all three buttons fit inside the safe
  /// rectangle automatically. When false, they can use the full window,
  /// including inset strips.
  ///
  /// Panels always stay inside the safe area regardless of this setting.
  final bool useSafeArea;

  /// Whether to temporarily hide dock and buttons when keyboard opens.
  ///
  /// When true, opening the software keyboard hides the dock and three
  /// buttons, releasing their space. When false (default), they remain
  /// visible and shift above the keyboard.
  final bool autoHideOnKeyboard;

  WorkspaceControls copyWith({bool? useSafeArea, bool? autoHideOnKeyboard}) {
    return WorkspaceControls(
      useSafeArea: useSafeArea ?? this.useSafeArea,
      autoHideOnKeyboard: autoHideOnKeyboard ?? this.autoHideOnKeyboard,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WorkspaceControls &&
          runtimeType == other.runtimeType &&
          useSafeArea == other.useSafeArea &&
          autoHideOnKeyboard == other.autoHideOnKeyboard;

  @override
  int get hashCode => useSafeArea.hashCode ^ autoHideOnKeyboard.hashCode;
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
