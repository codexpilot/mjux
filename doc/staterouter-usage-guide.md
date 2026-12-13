# StateRouter and AbstractRenderer Usage Guide

**Version:** 1.0  
**Date:** 2026-12-14  
**Audience:** Flutter developers using MJUX with JCore

---

## Overview

This guide shows how to use StateRouter and AbstractRenderer to build reactive Flutter panels that observe state changes from JCore's SurfaceController.

**Architecture Flow:**
```
SurfaceController → StateRouter.notify() → AbstractRenderer.onStateChange() → setState() → UI rebuilds
```

---

## AbstractRenderer Mixin

AbstractRenderer is a mixin for Flutter State classes that provides automatic enrollment/unrollment from StateRouter notifications.

### Basic Usage

```dart
class MyPanel extends StatefulWidget {
  final StateRouter router;
  final StateHandle handle;
  
  const MyPanel({
    super.key,
    required this.router,
    required this.handle,
  });

  @override
  State<MyPanel> createState() => _MyPanelState();
}

class _MyPanelState extends State<MyPanel> with AbstractRenderer {
  // Local state fields
  String _selectedId = '';
  bool _isLoading = false;
  
  @override
  void initState() {
    super.initState();
    enrollRenderer(widget.router, widget.handle);
  }
  
  @override
  void dispose() {
    disposeRenderer();
    super.dispose();
  }
  
  @override
  void onInitialState(Map<String, dynamic> state) {
    // Load initial state WITHOUT calling setState()
    // This runs synchronously during enrollRenderer()
    _selectedId = state['selectedId'] ?? '';
    _isLoading = state['isLoading'] ?? false;
  }
  
  @override
  void onStateChange(Map<String, dynamic> changes) {
    // React to state changes with setState()
    setState(() {
      if (changes.containsKey('selectedId')) {
        _selectedId = changes['selectedId'];
      }
      if (changes.containsKey('isLoading')) {
        _isLoading = changes['isLoading'];
      }
    });
  }
  
  @override
  Widget build(BuildContext context) {
    return Text('Selected: $_selectedId');
  }
}
```

### Lifecycle Methods

| Method | When Called | Purpose | setState? |
|--------|-------------|---------|-----------|
| `enrollRenderer()` | `initState()` | Subscribe to state changes | No |
| `onInitialState()` | During enrollment (sync) | Load initial state | **NO** |
| `onStateChange()` | On each state update | React to changes | **YES** |
| `unrollRenderer()` | `dispose()` or manual | Unsubscribe | No |
| `disposeRenderer()` | `dispose()` | Cleanup everything | No |

**Key Rule:** Use `onInitialState()` to load state **without** `setState()`. Use `onStateChange()` to react **with** `setState()`.

---

## State Update Patterns

### Sparse Updates

StateRouter delivers **sparse updates** - only changed fields are included:

```dart
// Controller updates only selectedId
router.notify(handle, {'selectedId': '42'});

// Panel receives ONLY {'selectedId': '42'}
// Other fields are NOT included, so check containsKey():
@override
void onStateChange(Map<String, dynamic> changes) {
  setState(() {
    if (changes.containsKey('selectedId')) {  // ✅ Correct
      _selectedId = changes['selectedId'];
    }
  });
}

// WRONG - will clear fields not in changes:
@override
void onStateChange(Map<String, dynamic> changes) {
  setState(() {
    _selectedId = changes['selectedId'];  // ❌ Wrong - null if not present
  });
}
```

### Type Safety

Cast types explicitly when extracting from Map:

```dart
@override
void onStateChange(Map<String, dynamic> changes) {
  setState(() {
    if (changes.containsKey('records')) {
      _records = (changes['records'] as List?)
          ?.cast<Map<String, dynamic>>() ?? [];
    }
    if (changes.containsKey('hasChanges')) {
      _hasChanges = changes['hasChanges'] as bool? ?? false;
    }
  });
}
```

---

## Sending Actions to Controller

Panels notify the StateRouter to trigger controller actions:

```dart
void _handleRecordTap(String recordId) {
  // Send sparse update - controller will process
  widget.router.notify(widget.handle, {
    'selectedRecordId': recordId,
  });
}

void _handleRefresh() {
  // Send action marker
  widget.router.notify(widget.handle, {
    'action': 'refresh',
  });
}

void _handleSave() {
  widget.router.notify(widget.handle, {
    'action': 'save',
  });
}
```

The controller observes these notifications and updates its state accordingly, which then flows back to the panel via `onStateChange()`.

---

## Integration with SurfaceController

### Setup

```dart
// 1. Create StateRouter
final router = StateRouter();

// 2. Create SurfaceController
final controller = SurfaceController(
  router: router,
  handle: router.register('app.workspace.surface', {}),
  dbContext: DbContext.instance,
  modelId: 104,
);

await controller.initialize('modelx');

// 3. Create Panel
ExampleCollectionPanel(
  router: router,
  handle: controller.handle,
)
```

### State Fields

Panels typically observe these SurfaceController fields:

| Field | Type | Description |
|-------|------|-------------|
| `selectedRecordId` | `String?` | Currently selected record ID |
| `records` | `List<Map>` | Collection rows from DbContext |
| `draft` | `RecordX?` | Active edit draft |
| `hasChanges` | `bool` | Whether draft has unsaved changes |
| `isLoading` | `bool` | Loading state |
| `isSaving` | `bool` | Save in progress |
| `visitToken` | `VisitToken?` | Current edit session token |
| `draftRevision` | `int` | Draft revision counter |
| `activePanel` | `String?` | Current panel key |
| `hasHistory` | `bool` | Whether back navigation available |

---

## Example: Collection Panel

See `ExampleCollectionPanel` for a complete example showing:

✅ Loading, empty, and error states  
✅ Record list with selection indicator  
✅ User interaction → StateRouter notification  
✅ Unsaved changes badge  
✅ Refresh action  
✅ Clean disposal  

**Key Features:**

1. **State-driven UI:** All UI decisions based on state fields
2. **Sparse updates:** Only update what changed
3. **Type-safe extraction:** Explicit casts and null-checks
4. **User actions:** Notify StateRouter, don't mutate state directly
5. **Lifecycle:** Enroll in `initState()`, dispose in `dispose()`

---

## Multiple Panels

Multiple panels can observe the same StateHandle:

```dart
Row(
  children: [
    Expanded(
      child: ExampleCollectionPanel(
        router: router,
        handle: handle,  // Same handle
        title: 'Primary',
      ),
    ),
    Expanded(
      child: ExampleCollectionPanel(
        router: router,
        handle: handle,  // Same handle
        title: 'Secondary',
      ),
    ),
  ],
)
```

Both panels receive the same state updates and stay synchronized automatically.

---

## Testing

### Unit Tests (AbstractRenderer)

```dart
test('renderer receives state changes', () {
  final router = StateRouter();
  final handle = router.register('test', {});
  final renderer = MockRenderer();
  
  renderer.enrollRenderer(router, handle);
  
  router.notify(handle, {'value': 42});
  
  expect(renderer.stateChanges[0]['value'], equals(42));
});
```

### Widget Tests (Panel)

```dart
testWidgets('panel updates on state change', (tester) async {
  final router = StateRouter();
  final handle = router.register('test', {'records': []});
  
  await tester.pumpWidget(
    MaterialApp(
      home: ExampleCollectionPanel(router: router, handle: handle),
    ),
  );
  
  router.notify(handle, {
    'records': [{'i': '1', 'n': 'Test'}],
  });
  
  await tester.pump();
  
  expect(find.text('Test'), findsOneWidget);
});
```

---

## Best Practices

### ✅ DO

- Call `enrollRenderer()` in `initState()`
- Call `disposeRenderer()` in `dispose()`
- Use `onInitialState()` to load initial state without `setState()`
- Use `onStateChange()` with `setState()` for updates
- Check `containsKey()` before accessing sparse update fields
- Cast types explicitly when extracting from Map
- Send actions via `router.notify()`, never mutate state directly

### ❌ DON'T

- Call `setState()` in `onInitialState()` (causes double-build)
- Assume all fields are present in `changes` (sparse updates!)
- Mutate state directly instead of notifying StateRouter
- Forget to call `disposeRenderer()` (memory leak)
- Access fields without null-checks
- Re-enroll without unrolling first

---

## Common Patterns

### Loading → Data → Empty

```dart
Widget _buildContent() {
  if (_isLoading) {
    return const Center(child: CircularProgressIndicator());
  }
  
  if (_records.isEmpty) {
    return Center(child: Text('No records'));
  }
  
  return ListView.builder(
    itemCount: _records.length,
    itemBuilder: (context, index) => _buildRow(_records[index]),
  );
}
```

### Error Handling

```dart
if (_errorMessage != null) {
  return Center(
    child: Column(
      children: [
        Icon(Icons.error_outline),
        Text(_errorMessage!),
        ElevatedButton(
          onPressed: _handleRetry,
          child: Text('Retry'),
        ),
      ],
    ),
  );
}
```

### Selection Indicator

```dart
ListTile(
  title: Text(record['n']),
  selected: record['i'] == _selectedRecordId,
  trailing: record['i'] == _selectedRecordId
    ? Icon(Icons.check_circle)
    : null,
  onTap: () => _handleSelect(record['i']),
)
```

---

## Performance Notes

- AbstractRenderer uses targeted notifications (only enrolled observers receive updates)
- StateRouter uses efficient slot reuse (16M slots, 255 reuses each)
- Sparse updates minimize data transfer
- `onInitialState()` avoids double-build during enrollment
- Generation checking prevents stale handle access

---

## Next Steps

After mastering AbstractRenderer:

1. **Week 4:** Integration tests and performance benchmarks
2. **Week 5-7:** Migrate Dataset panels to new architecture
3. **Week 8-9:** ContextStudio adoption

---

## References

- [StateRouter API](/jcore/dart/lib/src/jux/state_router.dart)
- [AbstractRenderer Mixin](/mjux/lib/src/state/abstract_renderer.dart)
- [SurfaceController](/jcore/dart/lib/src/jux/surface_controller.dart)
- [ExampleCollectionPanel](/mjux/lib/src/jux/panelx/example_collection_panel.dart)
- [Integration Tests](/mjux/test/jux/example_collection_panel_test.dart)
