/// Workspace size class codes for adaptive native layouts.
///
/// Defines the four workspace size classes (Compact, Medium, Full, Ultra)
/// and provides width-based classification according to the native workspace
/// layout specification.
///
/// Size classes are NEVER persisted as user preferences. They are computed
/// on every resize, rotation, split-view change, or fold/unfold event.
///
/// See: doc/architecture/native-workspace-layout.md
library;

import 'package:jcore/jux.dart' show WorkspaceBar;

const double kNativeWorkspaceBreakpoint = WorkspaceBar.compactBreakpoint;

/// Workspace size class codes.
///
/// Computed from window width before dock/inset deductions.
/// Never persisted as user preference.
class WorkspaceSizeClass {
  /// Compact: Window width below 600dp.
  ///
  /// - Auto dock: Bottom bar
  /// - Max surface layout: Single-pane (1 panel)
  /// - Typical devices: Phones in portrait, narrow windows
  static const int compact = 1;

  /// Medium: Window width 600dp to under 840dp.
  ///
  /// - Auto dock: Icon-only rail (left in LTR, right in RTL)
  /// - Max surface layout: List-detail (up to 2 panes)
  /// - Typical devices: Phones in landscape, small tablets, narrow desktop windows
  static const int medium = 2;

  /// Full: Window width 840dp to under 1200dp.
  ///
  /// - Auto dock: Icon-only rail (left in LTR, right in RTL)
  /// - Max surface layout: List-detail (up to 2 panes)
  /// - Typical devices: Tablets, medium desktop windows
  static const int full = 3;

  /// Ultra: Window width 1200dp and above.
  ///
  /// - Auto dock: Icon-only rail (left in LTR, right in RTL)
  /// - Max surface layout: Three-pane (up to 3 panes)
  /// - Typical devices: Large tablets, desktop windows, external monitors
  static const int ultra = 4;

  /// Computes the workspace size class from the current window width.
  ///
  /// Measure the window width BEFORE deducting dock, safe areas, dividers,
  /// or hinge clearance. Use `MediaQuery.sizeOf(context).width`, not surfaceBounds.
  ///
  /// Breakpoints (inclusive lower bound, exclusive upper bound):
  /// - Below 600dp → [compact]
  /// - 600dp to under 840dp → [medium]
  /// - 840dp to under 1200dp → [full]
  /// - 1200dp and above → [ultra]
  ///
  /// Compare unrounded width values with the thresholds. Do not round or
  /// truncate before comparison.
  ///
  /// Example:
  /// ```dart
  /// final width = MediaQuery.sizeOf(context).width;
  /// final sizeClass = WorkspaceSizeClass.fromWidth(width);
  /// ```
  static int fromWidth(double width) {
    if (width < kNativeWorkspaceBreakpoint) {
      return compact;
    } else if (width < 840.0) {
      return medium;
    } else if (width < 1200.0) {
      return full;
    } else {
      return ultra;
    }
  }

  /// Returns true if the given size class prefers bottom bar in auto mode.
  ///
  /// This is the placement that [DockPlacement.auto] resolves to for this
  /// size class in LTR text direction. RTL mirrors leftRail to rightRail.
  ///
  /// - [compact]: bottomBar (true)
  /// - [medium]: leftRail (LTR) / rightRail (RTL) (false)
  /// - [full]: leftRail (LTR) / rightRail (RTL) (false)
  /// - [ultra]: leftRail (LTR) / rightRail (RTL) (false)
  static bool prefersBottomBar(int sizeClass) => sizeClass == compact;
}
