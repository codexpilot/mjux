# PanelToolbar to PanelCommandBar Migration Guide

**Last updated:** 2026-12-27
**Target:** MJUX 1.x

## Migration

`PanelToolbar` has been removed. Use `PanelCommandBar.fromCommands` when the
host owns a list of commands and dispatches them by key:

```dart
PanelCommandBar.fromCommands(
  panelKey: 'tablex_form',
  commands: const [
    CommandDef(command: 'save', label: 'Save'),
    CommandDef(command: 'cancel', label: 'Cancel'),
  ],
  onCommand: handleCommand,
  isEnabled: canInvoke,
)
```

The direct constructor requires a panel key and command list. It accepts an
optional Back button, an enabled predicate, and collection view state.
Collection controls use `collectionView`, `resolution`,
`currentPreference`, and `onViewPreferenceChanged`. The old
`viewSelector`, `selectedView`, and `onViewChange` fields are not part of
the current API.

The `PanelCommandBar(view:, emit:)` constructor renders the ActionX commands
already resolved by a `PanelView`. It lets RecordPanel apply its current
permissions, validation, save state and event dispatcher. Use this constructor
when the host already works with that renderer view. Otherwise use
`fromCommands`.

| Removed PanelToolbar option | Current approach |
| --- | --- |
| `height` | The command row reserves 48 dp when it has commands or a collection selector. |
| `sections` | The command bar measures labels and arranges commands for available width. |
| `commands` | Supply `CommandDef(command:, label:)` values to `fromCommands`. |
| `onCommand` | Continue to dispatch using the command string. |
| `showBack` and `onBack` | Use the optional Back parameters on `fromCommands`. |
| `enabled` | Supply `isEnabled` and keep authorization checks in the host dispatcher. |
| Old view selector arguments | Supply `collectionView`, `resolution`, `currentPreference`, and `onViewPreferenceChanged`. |

## Width and command behavior

The row measures resolved labels with `TextPainter`, using current text scale,
locale and available height. It moves other commands into More first. Back and
Save stay visible while they fit. Back can use an icon-only button. If the row
is still too narrow, Save can move into More as well.

Direct buttons and overflow items use the same localized text reference and
Panel command accessibility path. A menu selection checks the supplied enabled
predicate again before dispatch. Hosts must also enforce authorization in their
own command handler.

When there are no commands and no collection selector, the widget shrinks to
zero height. With either present, it reserves its 48 dp row. Keep that behavior
in mind when placing an optional bar inside another layout.

## Collection mode selector

Provide the view definition, its current layout resolution, the current
preference and an update callback:

```dart
PanelCommandBar.fromCommands(
  panelKey: 'tablex_list',
  commands: const [],
  onCommand: handleCommand,
  collectionView: panel.collectionView,
  resolution: resolution,
  currentPreference: preference,
  onViewPreferenceChanged: updatePreference,
)
```

The selector uses a popup when its slot is narrower than 64 dp for Auto and
each available collection mode. This keeps every mode reachable on narrow
screens. At 320 dp with three modes and no commands, the segmented control has
room to appear.

## Surface layout retention

`JuxSurfaceLayout` wraps a retained Panel with its outline only in multi-Panel
layouts. The outline stays outside the keyed retained subtree. When a layout
switches between a single Panel and multiple Panels, the same editor element
keeps its focus and unsaved text.

## Verification

Run these tests from the MJUX checkout:

```sh
flutter test --no-pub --reporter expanded test/panel/panel_command_bar_test.dart
flutter test --no-pub --reporter expanded test/surface_panel_layout_test.dart
flutter analyze --no-pub
```

TestApp additionally exercises the collection selector and command targets in
[`semantics_collection_test.dart`](../../aix/testapp/test/semantics_collection_test.dart),
[`semantics_binding_test.dart`](../../aix/testapp/test/semantics_binding_test.dart),
and [`semantics_controls_test.dart`](../../aix/testapp/test/semantics_controls_test.dart).

## References

- [PanelCommandBar implementation](../lib/src/panel/panel_command_bar.dart)
- [Surface layout implementation](../lib/src/layout/surface_panel_layout.dart)
- [PanelCommandBar regression test](../test/panel/panel_command_bar_test.dart)
- [Retained editor regression test](../test/surface_panel_layout_test.dart)
