# Changelog

All notable changes to MJUX will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Added
- Apps can set `JuxApp.signInLogo` to show their own logo above the sign-in title. The blue grid remains the default.
- Completed the shared JUX message packs for English (`en`), Burmese (`my`), Chinese (`zh`), and Thai (`th`), including the remaining validation, selector, workspace, password, and related-record strings.
- Added `JuxSurfaceLayout`, which renders all six JCore Surface arrangements and persists independent horizontal and center-stack split weights.
- Added minimum-fit fallback that shows the active Panel alone while retaining other Panel widget state offstage through width and height changes.
- Added required, unique host-owned logical identities for Panel and column splitters, preserved local column weights across fallback, retained parked viewport dimensions, and excluded parked Panel controls from focus.

### Fixed
- Preserved editor focus and unsaved text when switching between single-Panel and multi-Panel layouts.
- Restored localized command names, hints and accessibility identifiers on direct buttons and overflow items. Open menus recheck command availability before dispatch.
- Kept collection mode icons available when the row has room for each option, including at 320 dp with no other commands.
- Allowed Tab and Shift+Tab to cross visible Panel boundaries and excluded parked controls from keyboard traversal.
- Cleared stale accessibility geometry when a retained Panel moves to another parent during layout changes.
- Preserved the last visible viewport, scroll offset and editor state when a parent changes constraints without rebuilding the Surface.
- Retained both split ratios through width fallback without a preference store. Disabled center adjustment and reset until stored weights finish loading, including an empty store.
- Distinguished missing and duplicate Panel and column identities in regression tests.
- Deferred dimensional selector text-controller synchronization until after build, avoiding a form state update during build when its selected value changes.
- Kept the minor Panel at its minimum width in Dual major/minor so the major Panel receives all remaining width.
- Kept center splitter IDs based on host-provided logical Panel identities rather than physical slot positions.
- Applied external center-split preference changes and based keyboard and drag adjustments on the currently visible divider position.
- Accumulated center-divider drag deltas within each frame and ignored preference notifications for other Surfaces.

### Changed
- **Panel Modernization:** Simplified panel component API and removed fixed height parameters
  - Deleted `PanelToolbar` class (-405 lines) and migrated to `PanelCommandBar.fromCommands()`
  - Removed `height` and `sections` parameters from `PanelTopBar` - now auto-sizes to content
  - Removed `titleBarHeight` parameter from `PanelScaffold` - AppBar now auto-sizes
  - Simplified title layout logic - removed complex sections-based positioning
  - Updated `RecordPanel` to use modernized component APIs
  - Net impact: ~515 lines removed across panel system
- **Performance Optimization:** Extracted `PanelTopBar` widget outside `StateRenderer` in `RecordPanel`
  - Collection view toggle no longer triggers full panel rebuild
  - Panel body preserves state during toolbar interactions
  - `PanelTopBar` now updates independently from panel content

### Technical Details
- **Files Changed:**
  - `lib/src/panel/panel_toolbar.dart` - Deleted (replaced by PanelCommandBar)
  - `lib/src/panel/panel_command_bar.dart` - Extended with .fromCommands() factory
  - `lib/src/panel/panel_top_bar.dart` - Removed height/sections parameters, simplified layout
  - `lib/src/panel/panel_scaffold.dart` - Removed titleBarHeight parameter, auto-size AppBar
  - `lib/src/panel/record_panel.dart` - Migrated to new APIs, restructured widget tree
  - `test/workspace/native_workspace_shell_test.dart` - Updated for auto-sizing behavior

### Impact
- **API Simplification:** Panel components now auto-size, reducing configuration complexity
- **Code Reduction:** Removed ~515 lines of fixed-height and sections-based layout code
- **Improved Maintainability:** Simpler layout logic, fewer parameters to manage
- **Breaking Changes:** Removed `PanelToolbar`, `height`/`sections`/`titleBarHeight` parameters
- **Migration Path:** Use `PanelCommandBar.fromCommands()` for toolbar functionality
- Improved UI responsiveness when switching between collection and inspection views
- Better state preservation for in-progress record edits
- Reduced widget rebuild overhead in record workspace
