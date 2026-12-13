# MJUX architecture

The host supplies its identity, theme, gateway and authorized actions.
[MetaXApp](../../lib/src/app/metax_app.dart) renders the JCore app controller.
Each authorized window has a JCore record workspace controller. Windows
attached to the same signed-in data scope share its StateRouter and DbContext.

## Boundaries

| Owner | Lifetime and work |
| --- | --- |
| Host | Configures the app and owns its transport. |
| JCore | Owns the session, destination history, retained surfaces, data queries, cache invalidation and sparse drafts. |
| MJUX | Observes typed state and manages Flutter layout, controls, focus, navigation widgets, dialogs and dock preferences. |

The [record workspace](../../lib/src/workspace/record_workspace.dart) mounts
one [record panel](../../lib/src/panel/record_panel.dart) for its active
surface. The panel submits commands through the workspace controller and
binds field updates to the active edit visit. A widget can detach while its
logical surface and draft remain available.

### Workspace variants

Desktop and mobile workspace definitions share one adaptive renderer.
The layout uses the available pane width before subtracting the dock. The
automatic dock uses the bottom bar below 600 dp and a side rail from 600 dp.
The medium, full and ultra classes start at 600, 840 and 1200 dp.
An explicit placement preference survives resizing. Layout changes keep
one active panel, its editor and its data subscription in place.

The host controls the navigation action. The layout callback exposes dock
settings. The same [geometry](../../lib/src/workspace/dock_geometry.dart)
defines dock bounds, surface space and corner reservations for panels.

## Rendering and state

[RendererRegistry](../../lib/src/renderer/renderer_registry.dart) checks
the app, workspace, surface, panel and control roles. A host may replace
presentation without moving ownership of the record into the widget.
See [typed subscriptions](../staterouter-usage-guide.md).

## Catalog subdivisions

The original catalog proposal grouped generic features into forms,
workspaces, collections and storyboards. The current package renders
collection, inspection and form panels in one workspace. A simultaneous
multi-panel storyboard remains a design proposal.

See the [feature record](../feature/README.md), [public API](../api/README.md)
and [component backlog](../plan/material-ui-component-gaps.md).
