# MJUX API

Import [package:mjux/mjux.dart](../../lib/mjux.dart) for Flutter components.
Import `package:jcore/jux.dart` for controllers, `SessionContext` and
`ActionContext`, and `package:jcore/metax.dart` for the gateway and data source.
Use the same JCore checkout throughout a consuming app.

## Application

Wrap [JuxApp](../../lib/src/app/jux_app.dart) in the host's Material app.
The host supplies the app ID, title, a stable JCore gateway, and any permitted
global actions. The host closes the HTTP client it creates.

```dart
import 'package:jcore/metax.dart';
import 'package:mjux/mjux.dart';

JuxApp buildApp(ApiGateway gateway) => JuxApp(
  appId: 'dataset',
  title: 'Dataset',
  gateway: gateway,
);
```

`JuxApp` creates and disposes its JCore app controller. It validates the
workspace schema before showing the channel selector. The selected window
supplies both the record controller and the scoped catalog data source.

## Workspace

Hosts that already own the JCore session can mount
[Workspace](../../lib/src/workspace/workspace.dart) directly.
Pass `controller: window.workspace`, `client: window` and a
[WorkspaceHost](../../lib/src/workspace/workspace_host.dart) for the same
channel. The caller owns the controller lifetime in this case.
The window implements JCore’s read-only `IWorkspaceData` contract. JCore keeps
the raw gateway behind its session and query services.

`WorkspaceHost` carries the session, authorized destinations, command
permissions, account callbacks, optional discard confirmation and
`WorkspaceAction` entries. A global action receives the Flutter build
context and JCore's current action context. The workspace rechecks the
active destination, panel and record after the action picker closes.

[AdaptiveWorkspaceRenderer](../../lib/src/workspace/adaptive_workspace_renderer.dart)
takes one layout callback. It passes the resolved dock geometry, available
size and a callback to open settings. Use `onNavigationPressed` to open the
host's navigation. `DockGeometry.headerInsets` computes the header space
for a resolved placement.

## Catalogs and account actions

[DomainSelector](../../lib/src/control/domain_selector.dart) accepts an
`IDomainSource`. Use `app.data!` for the initial channel list and the
selected window for a form. The flat and dimensional TypeX selectors
accept an `ITypeSource`. Both selectors and the inspection label share
[loading and retry behavior](../../lib/src/control/type_catalog_builder.dart).
Retry requests a new snapshot even if the previous response was empty.

Related labels use `loadLabels: window.resolveRelatedLabels`. The password
dialog accepts only `onSubmit: window.changePassword`. A read-only example
can supply catalog data without implementing an account operation.

## Surface layouts

[`JuxSurfaceLayout`](../../lib/src/layout/surface_panel_layout.dart) renders
the sixteen JCore `SurfaceLayoutKind` arrangements. Supply a stable `surfaceKey`,
map each slot to a widget in `panels`, and provide unique logical IDs in
`panelIdentities` and `columnIdentities`. In L4, the
`centerColumn` column contains the `center` and `subpanel` slots. Its height
divider works independently of the column dividers.

Pass `activePanelIdentity` and `onPanelActivated` to keep the host's active
Panel aligned with focus. Focus entering a visible Panel or a pointer press
inside it reports that Panel's logical identity. When the active identity
changes, the visible Panel receives focus unless one of its descendants already
has it. Set `allowPanelFocus` to false for retained, inactive Surfaces. Keep the
active Panel in the visible arrangement, and set `activeSlot` to its current
slot so it also wins when the full layout cannot fit. If width runs short, that
Panel fills the Surface. If only the center stack is too short, the side Panels
stay visible. Hidden Panels stay mounted and release keyboard focus. Tab and
Shift+Tab cross the visible Panel groups and reach the dividers and host
controls. Each retained Panel reuses its last visible layout constraints while
parked, even when the Surface widget stays unchanged. In the major/minor layout,
`majorOnLeading` controls the order and the minor Panel keeps its minimum width.

The Surface holds column and center weights separately for its lifetime when
no preference controller is supplied. Use a new `surfaceKey` for a different
Surface. With `PanelLayoutPreferences`, wait for readiness before adjusting or
resetting the center split. Up and Down move it by 16 dp from the displayed
position, bounded by `minimumStackPaneExtent`. Home resets that split alone.
All three weighted triples use the column keys `left`, `center` and `right`.
L4 uses `centerColumn` for its stacked pair.

The two-column comparison layouts use `left` and `right` column keys.
L3D and L3E bind `left`, `rightTop` and `rightBottom` and start at 3:2
or 2:3. L3F and L3G bind `leftTop`, `leftBottom` and `right` and start
at 2:3 and 3:2 respectively. L4A binds `leftTop`, `leftBottom`, `rightTop`
and `rightBottom`. Its widest cell sets both column minimums. All five divide
stacked rows equally without a divider. If two rows of
`minimumStackPaneExtent` cannot fit, the active Panel fills the Surface.

L3H and L3I share the slots `top`, `major` and `minor`. The lower columns
use three and two Bars at minimum, in opposite orders. L3J uses `top`,
`first` and `second`. Its two equal columns share a width rule. In all three,
`top` spans the Surface and has no separate column identity. The top row
takes its declared height and the remaining height goes to the lower pair.
Use `SurfaceStackSizing.forTopRow(layout).minimumHeight` for fallback checks.

## Panels and controls

[`BarLayout`](../../lib/src/layout/bar_layout.dart) places each `BarItem`
using its JCore `IBar`. The enclosing `WorkspaceBars` provides the shared
content span and capacity. Omitted field requests wrap with equal weights.
The [dock](../../lib/src/workspace/dock_geometry.dart) uses
`WorkspaceDef.bar.dock.span` (50 dp by default). The Workspace preserves
an explicit rail preference when a window at or below 375 dp needs a bottom dock.

[RecordPanel](../../lib/src/panel/record_panel.dart) is internal. The active
panel definition selects the body and commands. `PanelTopBar` and
`PanelToolbar` each use 50 dp. The toolbar moves commands that do not fit
into its menu. `FormBody` binds fields to the current edit visit and
keeps Flutter text selection and composition local.

Use [RendererRegistry](../../lib/src/renderer/renderer_registry.dart) for
custom presentation. Overrides select a role and a supported UIX ID or
control code. Both workspace UIX IDs share one renderer. Invalid and
duplicate overrides fail validation. The [renderer guide](../staterouter-usage-guide.md)
covers observer lifetimes.

## Hello World

The [example app](../../example/lib/main.dart) uses the public
[PanelScaffold](../../lib/src/panel/panel_scaffold.dart) directly as
its Material home. A static panel needs only a title and a body.
