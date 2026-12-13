# StateRouter and Flutter renderers

JCore registers the app, workspace and each retained record surface.
MJUX observes those owners through
[StateRenderer](../lib/src/renderer/abstract_renderer.dart).
The observer owns its subscription. The controller owns the record and draft.

## Bind a surface

```dart
import 'package:flutter/widgets.dart';
import 'package:jcore/jux.dart';
import 'package:mjux/mjux.dart';

Widget recordCount(RecordWorkspaceController workspace, SurfaceController surface) {
  return StateRenderer<SurfaceController>(
    router: workspace.router,
    handle: surface.handle,
    interests: const {'snapshot'},
    builder: (context, current) => Text('${current.records.length} records'),
  );
}
```

Pass the handle and router from the same scope. The initial value comes
from enrollment. Later updates use the current typed owner. When the
router, handle, interests or visit changes, the renderer cancels its own
observer and binds again. Flutter disposal releases the observer.

## Edit one field

The [record panel](../lib/src/panel/record_panel.dart) captures the current
edit visit, observes `field.<code>` and sends typed input to
`workspace.updateField(surface, visit, code, value)`. JCore checks the
visit and editability before changing the draft. A separate observer
updates Save availability. The toolbar submits commands through
`workspace.dispatch`.

The [form body](../lib/src/panel/form_body.dart) owns Flutter text controllers
and preserves intermediate input and cursor position. A renderer replacement
can reparent an editor while the same JCore owner stays attached.

## Custom widgets

For a custom stateful widget, use `AbstractRenderer.bindRenderer<T>` in
`initState`, call `unrollRenderer()` before switching targets, and call
`disposeRenderer()` during disposal. Avoid retaining a second copy of
the record in the widget.

## Verification

Run `flutter test test/abstract_renderer_test.dart test/renderer_registry_test.dart`
from the MJUX root. In the AIX checkout, run
`flutter test test/examples/storage_profiles_workflow_test.dart` from
`dataset/` to exercise edits, retries, draft guards and resize continuity.
