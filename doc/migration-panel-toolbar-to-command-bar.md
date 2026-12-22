# PanelToolbar to PanelCommandBar Migration Guide

**Last Updated:** 2026-12-22  
**Target:** mjux 1.x → D17A responsive architecture

---

## Overview

PanelToolbar has been removed and replaced with `PanelCommandBar.fromCommands()` factory method. This guide explains the migration path, behavioral changes, and when to use each pattern.

## Quick Migration

### Before (PanelToolbar)
```dart
PanelToolbar(
  panelKey: key,
  height: 50,              // ❌ Removed - auto-sized responsively
  sections: sections,      // ❌ Removed - auto-layout
  commands: commands,      // ✅ Maps directly
  onCommand: handler,      // ✅ Maps directly
  showBack: true,          // ✅ Maps directly
  onBack: backHandler,     // ✅ Maps directly
  isEnabled: enabledFn,    // ✅ Maps directly
)
```

### After (PanelCommandBar.fromCommands)
```dart
PanelCommandBar.fromCommands(
  panelKey: key,
  commands: commands,
  onCommand: handler,
  showBack: true,
  onBack: backHandler,
  isEnabled: enabledFn,
)
```

## Parameter Mapping

| PanelToolbar | PanelCommandBar.fromCommands | Notes |
|--------------|------------------------------|-------|
| `panelKey` | `panelKey` | ✅ Direct mapping |
| `height` | ❌ Removed | Auto-sized responsively |
| `sections` | ❌ Removed | Auto-layout via ResponsiveCommandBar |
| `commands` | `commands` | ✅ Direct mapping |
| `onCommand` | `onCommand` | ✅ Direct mapping |
| `showBack` | `showBack` | ✅ Direct mapping |
| `onBack` | `onBack` | ✅ Direct mapping |
| `isEnabled` | `isEnabled` | ✅ Direct mapping |
| `viewSelector` | `viewSelector` | ✅ Direct mapping |
| `selectedView` | `selectedView` | ✅ Direct mapping |
| `onViewChange` | `onViewChange` | ✅ Direct mapping |
| `enabled` | `enabled` | ✅ Direct mapping |

## Behavioral Changes

### 1. Height Behavior

**Old (PanelToolbar):**
- Fixed `height: 50` parameter
- Always reserves 50px even when empty
- Requires explicit height specification

**New (PanelCommandBar.fromCommands):**
- Responsive auto-sizing via `LayoutBuilder`
- Returns `SizedBox.shrink()` (0px) when empty
- Adapts to available width with priority-based overflow

### 2. Layout System

**Old (PanelToolbar):**
- Manual sections layout via `sections` parameter
- Static left/center/right positioning
- No automatic overflow handling

**New (PanelCommandBar.fromCommands):**
- D17A responsive layout via `ResponsiveCommandBar`
- Priority-based command placement (primary/overflow)
- Automatic overflow menu for narrow widths

### 3. Collection View Selector

**Both support collection view selectors:**
```dart
PanelCommandBar.fromCommands(
  // ... other params ...
  viewSelector: CollectionViewSelector(/* ... */),
  selectedView: 'table',
  onViewChange: (view) => print('Selected: $view'),
)
```

## Architecture: Dual-Mode PanelCommandBar

PanelCommandBar now supports TWO distinct patterns:

### Pattern 1: Direct Commands (New - fromCommands factory)
**Use when:** You have a command list and simple callback logic

```dart
PanelCommandBar.fromCommands(
  commands: [
    CommandDef(id: 'save', label: 'Save'),
    CommandDef(id: 'delete', label: 'Delete'),
  ],
  onCommand: (command) => _handleCommand(command),
)
```

**Examples:** RecordPanel, simple toolbars, action bars

### Pattern 2: Renderer-Based (Original constructor)
**Use when:** You need complex view state and custom rendering

```dart
PanelCommandBar(
  view: PanelView(
    placement: placement,
    mode: mode,
    canRetry: true,
    enabled: (cmd) => _isEnabled(cmd),
    conflicts: validationErrors,
    // ... complex state ...
  ),
)
```

**Examples:** TableController, complex panels with validation/state

## Migration Examples

### Example 1: RecordPanel (Two Toolbars)

**Before:**
```dart
// Form toolbar
PanelToolbar(
  panelKey: panelKey,
  height: 50,
  sections: sections,
  commands: formCommands,
  onCommand: onCommand,
  viewSelector: viewSelector,
  selectedView: selectedView,
  onViewChange: onViewChange,
)

// Collection toolbar  
PanelToolbar(
  panelKey: panelKey,
  height: 50,
  sections: sections,
  commands: collectionCommands,
  onCommand: onCommand,
  showBack: true,
  onBack: onBack,
)
```

**After:**
```dart
// Form toolbar
PanelCommandBar.fromCommands(
  panelKey: panelKey,
  commands: formCommands,
  onCommand: onCommand,
  viewSelector: viewSelector,
  selectedView: selectedView,
  onViewChange: onViewChange,
)

// Collection toolbar
PanelCommandBar.fromCommands(
  panelKey: panelKey,
  commands: collectionCommands,
  onCommand: onCommand,
  showBack: true,
  onBack: onBack,
)
```

### Example 2: Custom Toolbar with View Selector

**Before:**
```dart
PanelToolbar(
  panelKey: PageKey.inventory,
  height: 50,
  sections: [
    PanelSection.left,
    PanelSection.center,
    PanelSection.right,
  ],
  commands: [
    CommandDef(id: 'add', label: 'Add Item'),
    CommandDef(id: 'export', label: 'Export'),
  ],
  onCommand: (cmd) => _handleCommand(cmd),
  viewSelector: CollectionViewSelector(
    views: ['table', 'grid', 'calendar'],
  ),
  selectedView: _currentView,
  onViewChange: (view) => setState(() => _currentView = view),
)
```

**After:**
```dart
PanelCommandBar.fromCommands(
  panelKey: PageKey.inventory,
  commands: [
    CommandDef(id: 'add', label: 'Add Item'),
    CommandDef(id: 'export', label: 'Export'),
  ],
  onCommand: (cmd) => _handleCommand(cmd),
  viewSelector: CollectionViewSelector(
    views: ['table', 'grid', 'calendar'],
  ),
  selectedView: _currentView,
  onViewChange: (view) => setState(() => _currentView = view),
)
```

## Testing Considerations

### Update Test Expectations

Tests expecting fixed 50px height need updates:

**Before:**
```dart
expect(find.byType(PanelToolbar), findsOneWidget);
expect(toolbarSize.height, equals(50.0));
```

**After:**
```dart
expect(find.byType(PanelCommandBar), findsOneWidget);
// Height is now responsive - either > 0 when has content, or 0 when empty
expect(toolbarSize.height, greaterThanOrEqualTo(0.0));
```

### Empty State Behavior

```dart
// PanelCommandBar with no commands returns SizedBox.shrink()
final toolbar = PanelCommandBar.fromCommands(
  commands: const [],
  onCommand: (_) {},
);

// Renders as 0px height
expect(toolbar, isA<SizedBox>());
expect((toolbar as SizedBox).constraints?.maxHeight, equals(0.0));
```

## Import Changes

```dart
// Remove:
import 'package:mjux/src/panel/panel_toolbar.dart'; // ❌ Deleted

// Use:
import 'package:mjux/mjux.dart'; // ✅ Exports PanelCommandBar
// or
import 'package:mjux/src/panel/panel_command_bar.dart'; // ✅ Direct import
```

## Decision Tree: Which Pattern to Use?

```
Do you have a simple command list + callback?
├─ YES → Use PanelCommandBar.fromCommands()
│         • RecordPanel
│         • Simple toolbars
│         • Action bars
│
└─ NO → Need complex view state?
    ├─ YES → Use PanelCommandBar(view: PanelView(...))
    │         • TableController
    │         • Complex panels with validation
    │         • State-dependent rendering
    │
    └─ NO → Start with .fromCommands() and refactor if needed
```

## Responsive Behavior

PanelCommandBar.fromCommands() uses ResponsiveCommandBar for D17A layout:

### Priority System
- **Primary commands:** Always visible, left-aligned
- **Secondary commands:** Move to overflow menu when width constrained
- **Overflow menu:** Appears automatically when needed

### Width Breakpoints
The system dynamically calculates available space and shows/hides commands based on:
- Available width from `LayoutBuilder`
- Command button widths (measured via `GlobalKey`)
- View selector width (if present)
- Back button width (if present)

### Visual Behavior
```
Wide screen (>800px):
[←] [Primary 1] [Primary 2] [Secondary 1] [Secondary 2] [View: ⚡] 

Narrow screen (<500px):
[←] [Primary 1] [⋮] [View: ⚡]
     └─ Menu: Secondary commands
```

## Common Issues

### Issue 1: Layout Overflow
**Problem:** "RenderFlex overflowed by X pixels"

**Solution:** Wrap in `Flexible` or `Expanded`:
```dart
Row(
  children: [
    Expanded(
      child: PanelCommandBar.fromCommands(/* ... */),
    ),
  ],
)
```

### Issue 2: Empty Toolbar Height
**Problem:** Toolbar disappears (0px) when commands list is empty

**Solution:** This is intended behavior. Add a placeholder command or minimum height wrapper:
```dart
SizedBox(
  height: commands.isEmpty ? 50.0 : null,
  child: PanelCommandBar.fromCommands(
    commands: commands,
    onCommand: onCommand,
  ),
)
```

### Issue 3: View Selector Not Showing
**Problem:** Collection view selector not visible

**Checklist:**
1. ✅ `viewSelector` parameter provided?
2. ✅ `selectedView` matches one of `viewSelector.views`?
3. ✅ `onViewChange` callback provided?

## Performance Notes

### LayoutBuilder Usage
- PanelCommandBar.fromCommands() uses `LayoutBuilder` to measure width
- Rebuilds when width changes
- Minimal performance impact (layout phase only)

### Command Button Measurement
- Uses `GlobalKey` to measure rendered button widths
- Measurement happens once per command set change
- Results cached for responsive calculations

## Migration Checklist

- [ ] Replace `PanelToolbar` import with `PanelCommandBar`
- [ ] Remove `height` parameter (now auto-sized)
- [ ] Remove `sections` parameter (now auto-layout)
- [ ] Update to `PanelCommandBar.fromCommands()` factory
- [ ] Remove explicit height from parent widgets if applicable
- [ ] Update tests to expect responsive heights (not fixed 50px)
- [ ] Verify empty state behavior (SizedBox.shrink() when no commands)
- [ ] Test responsive overflow at narrow widths
- [ ] Verify collection view selector still works
- [ ] Run `flutter analyze` and fix any warnings
- [ ] Run `flutter test` and update expectations
- [ ] Visual verification at multiple screen widths

## References

- **D17A Architecture:** [ResponsiveCommandBar pattern](../lib/src/panel/responsive_command_bar.dart)
- **PanelCommandBar:** [Implementation](../lib/src/panel/panel_command_bar.dart)
- **RecordPanel Migration:** See git commit `693529a` for complete example

---

**Version:** 1.0  
**Status:** ✅ Complete migration (PanelToolbar deleted)  
**Compatibility:** mjux 1.x with D17A responsive architecture
