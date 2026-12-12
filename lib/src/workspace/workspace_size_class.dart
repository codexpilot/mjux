/// Workspace size class computation for adaptive native layouts.
///
/// Defines the four workspace size classes (Compact, Medium, Full, Ultra)
/// and provides width-based classification according to the native workspace
/// layout specification.
library;

/// Workspace size class based on window width.
///
/// Each class has a fixed numeric value for safe enum ordering and serialization.
/// The size class is computed from the current window width and determines the
/// maximum surface layout (single-pane, list-detail, or three-pane).
///
/// Size classes are NEVER persisted as user preferences. They are computed
/// on every resize, rotation, split-view change, or fold/unfold event.
///
/// See: doc/architecture/native-workspace-layout.md
enum WorkspaceSizeClass {
  /// Compact: Window width below 600dp.
  ///
  /// - Auto dock: Bottom bar
  /// - Max surface layout: Single-pane (1 panel)
  /// - Typical devices: Phones in portrait, narrow windows
  compact(1),

  /// Medium: Window width 600dp to under 840dp.
  ///
  /// - Auto dock: Icon-only rail (left in LTR, right in RTL)
  /// - Max surface layout: List-detail (up to 2 panes)
  /// - Typical devices: Phones in landscape, small tablets, narrow desktop windows
  medium(2),

  /// Full: Window width 840dp to under 1200dp.
  ///
  /// - Auto dock: Icon-only rail (left in LTR, right in RTL)
  /// - Max surface layout: List-detail (up to 2 panes)
  /// - Typical devices: Tablets, medium desktop windows
  full(3),

  /// Ultra: Window width 1200dp and above.
  ///
  /// - Auto dock: Icon-only rail (left in LTR, right in RTL)
  /// - Max surface layout: Three-pane (up to 3 panes)
  /// - Typical devices: Large tablets, desktop windows, external monitors
  ultra(4);

  const WorkspaceSizeClass(this.code);

  /// Fixed numeric code for this size class.
  ///
  /// Codes are explicitly assigned to allow enum reordering without breaking
  /// serialization. Use this code for logging and debugging, never for persistence.
  final int code;

  /// Computes the workspace size class from the current window width.
  ///
  /// Measure the window width BEFORE deducting dock, safe areas, dividers,
  /// or hinge clearance. Use `MediaQuery.sizeOf(context).width`, not surfaceBounds.
  ///
  /// Breakpoints (inclusive lower bound, exclusive upper bound):
  /// - Below 600dp → [WorkspaceSizeClass.compact]
  /// - 600dp to under 840dp → [WorkspaceSizeClass.medium]
  /// - 840dp to under 1200dp → [WorkspaceSizeClass.full]
  /// - 1200dp and above → [WorkspaceSizeClass.ultra]
  ///
  /// Compare unrounded width values with the thresholds. Do not round or
  /// truncate before comparison.
  ///
  /// Example:
  /// ```dart
  /// final width = MediaQuery.sizeOf(context).width;
  /// final sizeClass = WorkspaceSizeClass.fromWidth(width);
  /// ```
  static WorkspaceSizeClass fromWidth(double width) {
    if (width < 600.0) {
      return WorkspaceSizeClass.compact;
    } else if (width < 840.0) {
      return WorkspaceSizeClass.medium;
    } else if (width < 1200.0) {
      return WorkspaceSizeClass.full;
    } else {
      return WorkspaceSizeClass.ultra;
    }
  }

  /// Returns the default auto-resolved dock placement for this size class.
  ///
  /// This is the placement that [DockPlacement.auto] resolves to for this
  /// size class in LTR text direction. RTL mirrors leftRail to rightRail.
  ///
  /// - [WorkspaceSizeClass.compact]: bottomBar
  /// - [WorkspaceSizeClass.medium]: leftRail (LTR) / rightRail (RTL)
  /// - [WorkspaceSizeClass.full]: leftRail (LTR) / rightRail (RTL)
  /// - [WorkspaceSizeClass.ultra]: leftRail (LTR) / rightRail (RTL)
  bool get prefersBottomBar => this == WorkspaceSizeClass.compact;

  @override
  String toString() => 'WorkspaceSizeClass.$name (code: $code)';
}
