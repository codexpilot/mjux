# Shared Flutter features

## Record editing

Dataset opens [MetaXApp](../../lib/src/app/metax_app.dart) and uses the same
[workspace](../../lib/src/workspace/record_workspace.dart) for ModelX and
TableX. JCore owns the current record, draft and query cache. The Flutter
view retains field focus and cursor position through dock changes.

## Rendering

- [Registry tests](../../test/renderer_registry_test.dart) cover renderer roles,
  overrides, persisted dock placement and editor survival.
- [Workspace tests](../../test/workspace/) cover corner reservations, embedded
  layouts, navigation callbacks and settings.
- [Panel tests](../../test/panel/) cover title rows, commands and overflow.
- [Observer tests](../../test/abstract_renderer_test.dart) cover the lifecycle
  of individual StateRouter subscriptions.

## Hello World

Run `flutter run -d macos` from [example/](../../example/) to open a
single panel. The [widget test](../../example/test/hello_world_test.dart)
starts the app and checks that the greeting appears inside the panel.
Run `flutter test` separately in the package and example directories.
