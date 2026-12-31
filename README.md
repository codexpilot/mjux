# MJUX

MJUX provides shared Flutter UI components, workspace management, and controls for AIX applications.

## Overview

MJUX is a Flutter package providing:
- **Application Shell:** Sign-in flow, domain selection, and authenticated workspace
- **Workspace Management:** Navigation, dock preferences, and window geometry
- **Panel System:** Collection view, inspection view, and form panels with toolbars
- **UI Controls:** Selectors, labels, dialogs, and data renderers
- **State Routing:** Typed StateRouter observers and renderer framework

## Quick Start

Place the MJUX checkout next to JCore in your workspace:

```bash
flutter pub get
flutter analyze
flutter test
```

## Usage

Import MJUX in your Flutter application:

```dart
import 'package:mjux/mjux.dart';
```

MJUX works with **JCore** for application state, record drafts, and data access.

## Bundled Surface layouts

[Four JSON assets](assets/layouts/) define the default Surface layouts for Compact, Medium, Full and Ultra. Load them once, then look up the requested layout whenever usable space changes.

```dart
final defaults = await SurfaceLayoutDefaults.load();
final request = defaults.layoutFor(5); // L2B
```

Pass a Surface's `layoutByBars` map to `load` to replace the bundled defaults. Keys are inclusive Bar minimums. A map containing only `{'2': 'L1'}` keeps L1 at every supported width. A lookup below the first minimum returns `null`.

At seven or more Bars, `L3A` puts the major column on the left (3:2:2), `L3B` in the center (2:3:2) and `L3C` on the right (2:2:3). The bundled Ultra layout uses `L3B`. Update older custom mappings that used `L3A` for the center to `L3B`.

Both `L2A` and `L2B` require five Bars, three for the major Panel and two for the minor Panel. At five Bars, `L3D` (3:2) and `L3E` (2:3) stack two equal-height Panels on the right. Their mirrors `L3F` (2:3) and `L3G` (3:2) stack them on the left. `L4A` is a grid of four equal cells starting at four Bars. All five arrangements are opt-in and need enough height for both rows.

L3H, L3I and L3J have a full-width top panel. Below it, L3H places a major
panel before a two-Bar minor panel, and L3I reverses the order. Both need
five Bars. L3J uses two equal columns starting at four Bars. Pass
`SurfaceStackSizing.forTopRow(layout)` to honor the layout's height rules.
The top row defaults to 180 dp and the lower row needs at least 160 dp.

This API reads metadata. The host checks available Panels, dock visibility, keyboard and geometry before rendering.

### Panel width rules

`JuxSurfaceLayout.columnWidths` accepts optional rules keyed by the geometry
column. For example, an L3B Surface can lock both sides and let the center
compress from four Bars to three.

```dart
const columnWidths = {
  'left': SurfaceColumnWidth(minimumBars: 2, locked: true),
  'center': SurfaceColumnWidth(minimumBars: 4, toleranceBars: 1),
  'right': SurfaceColumnWidth(minimumBars: 2, locked: true),
};
```

Catalog, Workspace and slot minimums remain hard limits. Stacked Panels use
one rule per column. Pass one shared rule for an equal grid. When space is
short, the variable columns shrink in proportion to their available tolerance.
Below the combined floor the existing active Panel fallback applies. When
space returns, the variable columns share surplus according to their weights.
Saved splits cannot move a locked column. The host configures overflow inside
each Body separately.

### Panel height and divider rules

For L4 pass a `SurfaceStackSizing` to `JuxSurfaceLayout.stackSizing`. Its
`top` and `bottom` rules use total Panel heights in dp. Use `minimumHeight`
when checking eligibility. It accounts for both tolerances and the 28 dp
divider when available. The divider requires two variable rows and
`allowResize`. Use `lockedRowHeight` for a fixed shared height in L3D through L3G
or L4A. The host checks full-height Panels and chooses the fallback order.

Set `allowColumnResize` independently to control manual column adjustments.
Variable columns and rows still resize with the window. Use `splitScope`
to separate divider preferences for different arrangements without changing
the retained Panel identities. A focused divider resets with Home or a
double-click. `CollectionViewBody.verticalScroll` controls vertical scrolling
independently of the table's horizontal scroll setting.

### Workspace drawers and Surface actions

The two workspace hosts share [the same drawers](lib/src/workspace/workspace_drawers.dart). Menu stays on the physical left and Account on the physical right in both reading directions.

| Control | Contents |
| --- | --- |
| Left drawer | **Workspace** shows the workspace name and settings. **Navigation** lists authorized destinations. |
| Right drawer | **Account** offers Change password and Sign out. **Application** shows the application title and Change domain when available. **Notifications** shows host content or an empty state. |
| FAB bottom sheet | Actions for the active Surface only. ContextStudio offers layouts and Compare. |
| Panel Action Bar | Actions for that Panel in inline, default or default auto-hide mode. |

Supply `notificationsBuilder` on `JuxApp` or a standalone `WorkspaceHost` to render the signed-in window's notifications. The drawer provides scrolling. Without a builder it displays **No notifications**.

### Panel actions

Collection, Inspection and Form use the same [PanelFrame](lib/src/panel/panel_frame.dart).
Set `actionBar` on the Panel definition or override it on a Surface placement.

```json
{"actionBar": {"placement": "inline", "showLabels": false}}
```

- `default` keeps actions below the title. A workspace definition with no setting uses this row.
- `inline` puts icons after the heading when the usable title row has at least
  three Bars (480 dp by default) and the measured heading and controls fit.
  A narrower panel falls back to the separate row until space returns.
- `autoHide` starts below the title, hides when scrolling down through the body
  and reappears when scrolling up or returning to the top.

A host can override one placement in `JuxApp`. The callback receives the
workspace placement key or the panel key for direct commands. Return `null`
to use the metadata for every other panel.

```dart
actionOptions: (key) => key == 'collection'
    ? const PanelActionBarConfig(placement: ActionBarPlacement.autoHide)
    : null,
```

Collections keep the first five controls fixed, including Create when available.
For Inspection and Form, the primary action takes one of those five slots.
A separate row pins Edit or Save at the trailing edge when space permits.
Additional actions scroll horizontally.
With less than 288 dp for six targets, reserve a scrollable slot and pin as
many controls as fit. Optional labels appear under icons on separate rows.
For custom panels, pass a `PanelActionBarConfig` to `PanelScaffold.actionBar`.
Use icon or menu buttons with tooltips for captions. Custom scaffolds and
direct command panels use the same default placement as record panels.
See the [frame tests](test/panel/panel_frame_test.dart) for examples.

### Collection controls

Add Carousel (4) to a Collection PanelX's `collectionView.modes` in any
layout. This example starts in Carousel and also offers List, Grid and Table.

```json
{
  "collectionView": {
    "modes": [1, 2, 3, 4],
    "defaultMode": 4,
    "titleField": "n",
    "supportingFields": ["c"]
  }
}
```

Carousel uses a horizontal list of cards. Drag the strip or use the arrows.
The cards send the same row selection as the other views. Changing the
selected record while the strip is hidden reveals that record on return.
Use `"auto"` for the normal width-based choice. List has priority over
Carousel when both are available at one Bar.

Refresh leads the permitted actions, followed by Change view when there are
multiple allowed views. A vertically stacked paged collection adds Filter
and Sort to the actions and keeps its count on the title row. Both panels
remain visible. The layout controls row heights and any adjustable divider.
Full-height collections keep their separate query row. Auto-hide preserves
filter focus and scroll position when the available height changes. A view
selection is checked against current permissions when the menu closes.

Paged collections default to a fixed bottom row with First, Previous, the
centered range and total, Next and Last. Every workspace collection uses
this default and keeps its own page. A custom host can explicitly set
`PanelView.showFirstLastPageButtons` to false for a two-button pager.
The standard footer keeps all four buttons visible and disabled for empty
or single-page results.

### Retained Panel state and command bars

`JuxSurfaceLayout` keeps each Panel under a stable logical identity while it
moves between layout slots. The one dp outline around a visible Panel is outside
that retained subtree. Changing to the single-Panel layout therefore preserves
the editor element, its focus and its unsaved text.

`PanelCommandBar` resolves command names, spoken names, hints and tooltips
from each command's text reference. The shared icon strip preserves command
identities and disabled states as the available width changes. Extra commands
scroll horizontally. Back belongs in the title. Change view uses one menu
with Auto and the permitted modes at every width.

Regression checks live in [`surface_panel_layout_test.dart`](test/surface_panel_layout_test.dart)
and [`panel_command_bar_test.dart`](test/panel/panel_command_bar_test.dart).
TestApp also checks collection mode and command accessibility in its
[Semantics Lab tests](../aix/testapp/test/semantics_collection_test.dart).

## Example

Run the Hello World example:

```bash
cd example/
flutter test
flutter run -d macos
```

The example renders a single MJUX panel without requiring a server or database.

## Architecture

| Component | Purpose |
|-----------|---------|
| [app/](lib/src/app/) | Sign-in, domain selection, authenticated window |
| [workspace/](lib/src/workspace/) | Navigation, host actions, dock preferences |
| [panel/](lib/src/panel/) | Collection, Inspection, Form panels with toolbars |
| [control/](lib/src/control/) | Selectors, labels, password dialog, data display |
| [renderer/](lib/src/renderer/) | StateRouter observers and renderer selection |

## Documentation

- **[API Documentation](doc/api/README.md)**
- **[Architecture Guide](doc/architecture/README.md)**
- **[StateRouter Usage Guide](doc/staterouter-usage-guide.md)**
- **[Feature Record](doc/feature/README.md)**
- **[Development Plan](doc/plan/README.md)**

See [doc/README.md](doc/README.md) for detailed documentation.

## Recent Changes

See [CHANGELOG.md](CHANGELOG.md) for detailed changes.

### Latest Updates
- ✅ **Performance Optimization:** Extracted `PanelTopBar` outside `StateRenderer`
  - Collection view toggle no longer triggers full panel rebuild
  - Panel body preserves state during toolbar interactions
  - Improved UI responsiveness in record workspace

## Testing

Run all tests:
```bash
flutter test
```

Verify code quality:
```bash
flutter analyze
```

## Integration

MJUX is used by:
- **ContextStudio:** MetaX metadata editor
- **Dataset:** Runtime client application (planned)

## Dependencies

MJUX integrates with:
- **JCore:** State management and data access
- **Flutter Material:** UI framework

## Development Guidelines

See [doc/mjux-development-guideline.md](doc/mjux-development-guideline.md) for coding standards and contribution guidelines.

## License

See repository root for license information.
