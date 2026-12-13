# MJUX API

Import [package:mjux/mjux.dart](../../lib/mjux.dart) for Flutter components.
Import `package:jcore/jux.dart` for controllers, `SessionContext` and
`ActionContext`, and `package:jcore/metax.dart` for the gateway and data source.
Use the same JCore checkout throughout a consuming app.

## Application

Wrap [MetaXApp](../../lib/src/app/metax_app.dart) in the host's Material app.
The host supplies the app ID, title, a stable JCore gateway, and any permitted
global actions. The host closes the HTTP client it creates.

```dart
import 'package:jcore/metax.dart';
import 'package:mjux/mjux.dart';

MetaXApp buildApp(MetaXGateway gateway) => MetaXApp(
  appId: 'dataset',
  title: 'Dataset',
  gateway: gateway,
);
```

`MetaXApp` creates and disposes its JCore app controller. It validates the
workspace schema before showing the channel selector. The selected window
supplies both the record controller and the scoped catalog data source.

## Workspace

Hosts that already own the JCore session can mount
[MetaXWorkspace](../../lib/src/workspace/record_workspace.dart) directly.
Pass the window's `RecordWorkspaceController`, its `MetaXDataSource` and a
[WorkspaceHost](../../lib/src/workspace/workspace_host.dart) for the same
channel. The caller owns the controller lifetime in this case.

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

## Panels and controls

[RecordPanel](../../lib/src/panel/record_panel.dart) is internal. The active
panel definition selects the body and commands. `PanelTopBar` and
`PanelToolbar` each use 60 dp. The toolbar moves commands that do not fit
into its menu. `MetaXFormBody` binds fields to the current edit visit and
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
