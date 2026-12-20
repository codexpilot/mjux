# Changelog

All notable changes to MJUX will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Added
- Completed the shared JUX message packs for English (`en`), Burmese (`my`), Chinese (`zh`), and Thai (`th`), including the remaining validation, selector, workspace, password, and related-record strings.
- Added `JuxSurfaceLayout`, which renders all six JCore Surface arrangements and persists independent horizontal and center-stack split weights.
- Added minimum-fit fallback that shows the active Panel alone while retaining other Panel widget state offstage through width and height changes.
- Added required, unique host-owned logical identities for Panel and column splitters, preserved local column weights across fallback, retained parked viewport dimensions, and excluded parked Panel controls from focus.

### Fixed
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
- **Performance Optimization:** Extracted `PanelTopBar` widget outside `StateRenderer` in `RecordPanel`
  - Collection view toggle no longer triggers full panel rebuild
  - Panel body preserves state during toolbar interactions
  - `PanelTopBar` now updates independently from panel content

### Technical Details
- **Files Changed:**
  - `lib/src/panel/record_panel.dart` - Restructured widget tree to prevent unnecessary rebuilds

### Impact
- Improved UI responsiveness when switching between collection and inspection views
- Better state preservation for in-progress record edits
- Reduced widget rebuild overhead in record workspace
