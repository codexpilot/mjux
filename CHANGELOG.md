# Changelog

All notable changes to MJUX will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Added
- Completed the shared JUX message packs for English (`en`), Burmese (`my`), Chinese (`zh`), and Thai (`th`), including the remaining validation, selector, workspace, password, and related-record strings.

### Fixed
- Deferred dimensional selector text-controller synchronization until after build, avoiding a form state update during build when its selected value changes.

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
