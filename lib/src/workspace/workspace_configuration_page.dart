import 'dart:async';

import 'package:jcore/jux.dart' show WorkspaceBar;
import 'package:material_ui/material_ui.dart';

import 'dock_placement.dart';
import 'workspace_layout_defaults.dart';
import 'workspace_layout_editor.dart';
import 'workspace_layout_preferences.dart';
import 'workspace_size_class.dart';

/// One draft for a single authorized workspace. The caller waits for the
/// scoped preferences to load and keeps their controller alive after entry.
class WorkspaceConfigurationPage extends StatefulWidget {
  const WorkspaceConfigurationPage({
    super.key,
    required this.title,
    required this.channel,
    required this.bar,
    required this.defaults,
    required this.preferences,
    required this.onConfirm,
    required this.onCancel,
    this.onSignOut,
  });

  final String title;
  final String channel;
  final WorkspaceBar bar;
  final WorkspaceLayoutDefaults defaults;
  final WorkspaceLayoutPreferences preferences;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final VoidCallback? onSignOut;

  @override
  State<WorkspaceConfigurationPage> createState() =>
      _WorkspaceConfigurationPageState();
}

String _format(double value) =>
    value % 1 == 0 ? value.toInt().toString() : value.toString();

class _WorkspaceConfigurationPageState
    extends State<WorkspaceConfigurationPage> {
  static const _edges = {
    DockPlacement.auto: 'Auto',
    DockPlacement.leftRail: 'Left',
    DockPlacement.rightRail: 'Right',
    DockPlacement.bottomBar: 'Bottom',
  };
  static const _anchors = {
    'topLeft': 'Top left',
    'topRight': 'Top right',
    'bottomLeft': 'Bottom left',
    'bottomRight': 'Bottom right',
    'relative': 'Relative',
  };

  late final _saved = widget.preferences.overrides;
  late bool _useSaved = _saved.isNotEmpty;
  late WorkspaceOverrides _draft = _copySaved();
  bool _changed = false;

  WorkspaceOverrides _copySaved() => {
    for (final group in _saved.entries) group.key: {...group.value},
  };

  void _start(bool saved) => setState(() {
    _useSaved = saved;
    _draft = saved ? _copySaved() : {};
    _changed = !saved && _saved.isNotEmpty;
  });

  void _edit(String group, String field, Object? value) => setState(() {
    (_draft[group] ??= {})[field] = value;
    _changed = true;
  });

  void _reset(String group, [String? field]) => setState(() {
    if (field != null) _draft[group]?.remove(field);
    if (field == null || _draft[group]?.isEmpty == true) _draft.remove(group);
    _changed = true;
  });

  void _resetPositions() {
    for (final key in ['primaryMenu', 'secondaryMenu', 'fab']) {
      if (_draft[key]?.containsKey('position') == true) _reset(key, 'position');
    }
  }

  Future<void> _editLayout() async {
    // Open the visual layout editor
    final editedDraft = await editWorkspaceLayout(
      context,
      base: widget.defaults,
      currentDraft: _draft,
      bar: widget.bar,
    );

    // If user confirmed changes, merge them into our draft
    if (editedDraft != null && mounted) {
      setState(() {
        // Merge the edited draft into our current draft
        for (final group in editedDraft.entries) {
          if (group.value.isNotEmpty) {
            (_draft[group.key] ??= {}).addAll(group.value);
          }
        }
        _changed = true;
      });
    }
  }

  // Keep incomplete numeric edits local, including either half of a position.
  // The same parser as persistence must accept every field before confirmation.
  Set<String> get _invalidGroups {
    final valid = WorkspaceLayoutDefaults.validateOverrides(_draft);
    return {
      for (final group in _draft.entries)
        if (valid[group.key]?.length != group.value.length) group.key,
    };
  }

  void _confirm() {
    if (_changed) {
      // apply publishes the new snapshot synchronously. The shared renderer
      // observes the queued write and reports any persistence failure.
      unawaited(
        widget.preferences.apply(
          _draft,
          resets: {WorkspacePreferenceReset.all},
        ),
      );
    }
    widget.onConfirm();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final base = widget.defaults.resolve(
      platform: Theme.of(context).platform,
      size: media.size,
      pixelRatio: media.devicePixelRatio,
      safeInsets: media.padding,
      displayFeatures: media.displayFeatures,
    );
    final current = base.withOverrides(_draft);
    final invalid = _invalidGroups;
    final entry = widget.onSignOut != null;
    final colors = Theme.of(context).colorScheme;
    final bars = current.barHeights;
    final width = media.size.width;
    final minimum = base.minWidthForSideDock ?? widget.bar.minWidthForSideDock;
    final rail = current.visiblePlacement.isSide;
    final visible = current.visiblePlacement != DockPlacement.hiddenDrawer;
    final edge = _edges[current.placement] ?? 'Auto';
    final thickness =
        bars.dockThickness ?? widget.bar.dock.span.toNum().toDouble();

    Widget section(
      String key,
      String title,
      IconData icon,
      String summary,
      List<Widget> fields,
    ) {
      final hasError = invalid.contains(key);
      return ExpansionTile(
        key: ValueKey(key),
        maintainState: true,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(
          hasError ? 'Check the highlighted values' : summary,
          style: hasError ? TextStyle(color: colors.error) : null,
        ),
        children: [
          ...fields,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: _draft.containsKey(key) ? () => _reset(key) : null,
              child: const Text('Reset section'),
            ),
          ),
        ],
      );
    }

    Widget button(
      String key,
      String title,
      IconData icon,
      WorkspaceButtonSettings settings,
    ) => section(
      key,
      title,
      icon,
      settings.visible
          ? '${_format(settings.sizeDp)} dp · ${_anchors[_anchor(settings.position)]}'
          : 'Hidden',
      [
        _toggle(key, 'visible', 'Show button', settings.visible),
        _number(key, 'sizeDp', 'Button size', settings.sizeDp),
        ..._position(key, settings.position),
      ],
    );

    final content = [
      ..._header(),
      if (rail && width <= minimum)
        _notice(
          'The $edge rail temporarily uses Bottom. It returns above ${_format(minimum)} dp.',
        )
      else if (rail && width < kNativeWorkspaceBreakpoint)
        _notice('A side rail leaves less room for content on a narrow screen.'),
      if (!current.primaryMenu.visible)
        _notice(
          visible
              ? 'Long-press or right-click the dock to open Workspace settings.'
              : 'The primary menu stays available while the dock is hidden.',
        ),
      const SizedBox(height: 12),
      section(
        'dock',
        'Dock',
        Icons.dock_outlined,
        visible ? '$edge · ${_format(thickness)} dp' : 'Hidden · $edge',
        [
          _toggle(
            'dock',
            'visible',
            'Show dock',
            visible,
            onChanged: (show) {
              if (show && current.placement == DockPlacement.hiddenDrawer) {
                _edit('dock', 'placement', DockPlacement.auto.name);
              }
              _edit('dock', 'visible', show);
            },
          ),
          _field(
            'dock',
            'placement',
            'Dock edge',
            Wrap(
              spacing: 6,
              children: [
                for (final option in _edges.entries)
                  ChoiceChip(
                    label: Text(option.value),
                    selected: option.value == edge,
                    onSelected: (_) {
                      if (current.placement == DockPlacement.hiddenDrawer) {
                        _edit('dock', 'visible', false);
                      }
                      _edit('dock', 'placement', option.key.name);
                    },
                  ),
              ],
            ),
          ),
          _number('dock', 'thicknessDp', 'Dock thickness', thickness),
          _number('dock', 'itemOffsetDp', 'Item offset', current.itemOffsetDp),
        ],
      ),
      section(
        'controls',
        'Controls',
        Icons.tune,
        'Safe Area ${current.useSafeArea ? 'on' : 'off'} · Auto-hide ${current.autoHideOnKeyboard ? 'on' : 'off'}',
        [
          _toggle('controls', 'useSafeArea', 'Safe Area', current.useSafeArea),
          _toggle(
            'controls',
            'autoHideOnKeyboard',
            'Auto-hide with keyboard',
            current.autoHideOnKeyboard,
          ),
        ],
      ),
      button('primaryMenu', 'Primary menu', Icons.menu, current.primaryMenu),
      button(
        'secondaryMenu',
        'Secondary menu',
        Icons.account_circle_outlined,
        current.secondaryMenu,
      ),
      button('fab', 'Global action button', Icons.apps, current.fab),
      section(
        'panelBars',
        'Panel bars',
        Icons.view_agenda_outlined,
        'Title ${_format(bars.titleBarHeight)} dp · Toolbar ${_format(bars.toolbarHeight)} dp',
        [
          _number(
            'panelBars',
            'titleBarHeightDp',
            'Title bar height',
            bars.titleBarHeight,
          ),
          _number(
            'panelBars',
            'toolbarHeightDp',
            'Toolbar height',
            bars.toolbarHeight,
          ),
          _font(bars.titleFontSize),
        ],
      ),
      const Divider(),
      Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        children: [
          TextButton(
            onPressed: _resetPositions,
            child: const Text('Reset positions'),
          ),
          TextButton(
            onPressed: () => _start(false),
            child: const Text('Reset all'),
          ),
        ],
      ),
    ];

    final page = Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: content,
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: widget.onCancel,
                        child: Text(entry ? 'Back' : 'Cancel'),
                      ),
                      FilledButton(
                        onPressed: invalid.isEmpty ? _confirm : null,
                        child: Text(entry ? 'Open workspace' : 'Apply'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!entry) return page;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) widget.onCancel();
      },
      child: page,
    );
  }

  List<Widget> _header() {
    final text = Theme.of(context).textTheme;
    return [
      Text('Workspace configuration', style: text.headlineSmall),
      const SizedBox(height: 8),

      Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 12,
              children: [
                Text(widget.title, style: text.titleMedium),
                Text(widget.channel, style: text.bodyLarge),
              ],
            ),
          ),
          if (widget.onSignOut != null)
            TextButton(
              onPressed: widget.onSignOut,
              child: const Text('Sign out'),
            ),
        ],
      ),
      if (widget.preferences.error case final error?)
        _notice(error)
      else if (widget.preferences.scope == null)
        _notice(
          'No account ID is available. Changes apply only to this session.',
        ),
      const SizedBox(height: 16),
      Text('Starting layout', style: text.titleMedium),
      Wrap(
        spacing: 8,
        children: [
          if (_saved.isNotEmpty)
            ChoiceChip(
              label: const Text('My saved layout'),
              selected: _useSaved,
              onSelected: (selected) {
                if (selected) _start(true);
              },
            ),
          ChoiceChip(
            label: const Text('Workspace defaults'),
            selected: !_useSaved,
            onSelected: (selected) {
              if (selected) _start(false);
            },
          ),
        ],
      ),
      if (_saved.isNotEmpty && (!_useSaved || _draft.isEmpty))
        _notice(
          'Confirming will clear your saved layout and keep only new edits.',
        ),
      const SizedBox(height: 16),
      FilledButton.tonal(
        onPressed: _editLayout,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.edit, size: 20),
            SizedBox(width: 8),
            Text('Edit layout'),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Drag the dock and buttons to reposition them visually',
        style: text.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ];
  }

  Widget _notice(String message) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.primary),
    ),
  );

  Widget _field(String group, String key, String label, Widget child) => Row(
    children: [
      Expanded(child: child),
      if (_draft[group]?.containsKey(key) == true)
        IconButton(
          tooltip: 'Reset $label',
          onPressed: () => _reset(group, key),
          icon: const Icon(Icons.undo),
        )
      else
        const SizedBox(width: 48),
    ],
  );

  Widget _toggle(
    String group,
    String key,
    String label,
    bool value, {
    ValueChanged<bool>? onChanged,
  }) => _field(
    group,
    key,
    label,
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      value: value,
      onChanged: onChanged ?? (v) => _edit(group, key, v),
    ),
  );

  Widget _number(String group, String key, String label, double fallback) =>
      _field(
        group,
        key,
        label,
        _NumberField(
          label: label,
          dimension: key,
          value: (_draft[group]?[key] as num?)?.toDouble() ?? fallback,
          onChanged: (v) => _edit(group, key, v),
        ),
      );

  Widget _font(double? size) {
    const group = 'panelBars';
    const key = 'titleFontSizeSp';
    final theme = Theme.of(context).textTheme.titleLarge?.fontSize ?? 22;
    return _field(
      group,
      key,
      'Title font size',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Title font size'),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Theme'),
                selected: size == null,
                onSelected: (_) => _edit(group, key, null),
              ),
              ChoiceChip(
                label: const Text('Custom'),
                selected: size != null,
                onSelected: (_) => _edit(group, key, size ?? theme),
              ),
            ],
          ),
          if (size != null || _draft[group]?[key] is num)
            _NumberField(
              label: 'Title size',
              dimension: key,
              value: (_draft[group]?[key] as num?)?.toDouble() ?? size!,
              onChanged: (v) => _edit(group, key, v),
            ),
        ],
      ),
    );
  }

  String _anchor(WorkspaceButtonPosition p) => switch (p.anchor) {
    Alignment.topLeft => 'topLeft',
    Alignment.topRight => 'topRight',
    Alignment.bottomLeft => 'bottomLeft',
    Alignment.bottomRight => 'bottomRight',
    _ => 'relative',
  };

  List<Widget> _position(String group, WorkspaceButtonPosition position) {
    // A partially entered pair is still one explicit choice. Never combine
    // one draft coordinate with another display's inherited position.
    final raw = _draft[group]?['position'] as Map<String, Object?>?;
    final mode = raw == null
        ? _anchor(position)
        : raw['anchor'] as String? ?? 'relative';
    final relative = mode == 'relative';
    final pair = raw?['relative'] as List<Object?>?;
    final x =
        (pair?[0] as num? ?? raw?['xDp'] as num?)?.toDouble() ??
        position.relative?.dx ??
        position.inset.dx;
    final y =
        (pair?[1] as num? ?? raw?['yDp'] as num?)?.toDouble() ??
        position.relative?.dy ??
        position.inset.dy;
    void update(String anchor, double dx, double dy) => _edit(
      group,
      'position',
      anchor == 'relative'
          ? {
              'relative': [dx, dy],
            }
          : {'anchor': anchor, 'xDp': dx, 'yDp': dy},
    );
    return [
      _field(
        group,
        'position',
        'Position',
        DropdownButtonFormField<String>(
          key: ValueKey(mode),
          initialValue: mode,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Position',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final e in _anchors.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (anchor) {
            if (anchor == null) return;
            if (anchor == 'relative' && !relative) {
              update(
                anchor,
                mode.endsWith('Left') ? 0 : 1,
                mode.startsWith('top') ? 0 : 1,
              );
            } else if (anchor != 'relative' && relative) {
              update(anchor, 0, 0);
            } else {
              update(anchor, x, y);
            }
          },
        ),
      ),
      if (relative) const Text('Use 0 to 1 for each axis, from the top left.'),
      _NumberField(
        label: 'Horizontal',
        dimension: relative ? 'relative' : 'xDp',
        value: x,
        onChanged: (v) => update(mode, v, y),
      ),
      _NumberField(
        label: 'Vertical',
        dimension: relative ? 'relative' : 'yDp',
        value: y,
        onChanged: (v) => update(mode, x, v),
      ),
    ];
  }
}

/// Keep the caret and unfinished text while typing. Resets and changes to
/// inherited values refresh only the affected fields.
class _NumberField extends StatefulWidget {
  const _NumberField({
    required this.label,
    required this.dimension,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final String dimension;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final _controller = TextEditingController(text: _format(widget.value));

  @override
  void didUpdateWidget(_NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value.isFinite &&
        double.tryParse(_controller.text) != widget.value) {
      _controller.text = _format(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (min, max) = WorkspaceLayoutDefaults.ranges[widget.dimension]!;
    final valid = widget.value >= min && widget.value <= max;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: TextField(
        controller: _controller,
        keyboardType: TextInputType.numberWithOptions(
          decimal: true,
          signed: min < 0,
        ),
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: widget.label,
          border: const OutlineInputBorder(),
          suffixText: switch (widget.dimension) {
            'relative' => null,
            'titleFontSizeSp' => 'sp',
            _ => 'dp',
          },
          errorText: valid ? null : 'Enter ${_format(min)}–${_format(max)}',
          errorMaxLines: 2,
        ),
        onChanged: (text) =>
            widget.onChanged(double.tryParse(text) ?? double.nan),
      ),
    );
  }
}
