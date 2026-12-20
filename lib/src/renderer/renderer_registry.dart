import 'package:flutter/widgets.dart';
import 'package:jcore/metax.dart';

import '../localization/ux_binding.dart';

enum RendererRole { app, workspace, surface, panel, control }

typedef RendererKey = (RendererRole, Object?);
typedef RendererBuilder = Widget Function(BuildContext context, Widget child);

/// Host decorations can wrap or replace a default without owning its state.
final class RendererRegistry {
  const RendererRegistry.defaults() : _builders = const {};

  factory RendererRegistry(
    Iterable<(RendererRole, Object?, RendererBuilder)> overrides,
  ) {
    final builders = <RendererKey, RendererBuilder>{};
    for (final (role, type, builder) in overrides) {
      final key = _key(role, type, 'override');
      if (builders.containsKey(key)) {
        throw FormatException('Duplicate renderer for $role $type.');
      }
      builders[key] = builder;
    }
    return RendererRegistry._(Map.unmodifiable(builders));
  }

  const RendererRegistry._(this._builders);
  final Map<RendererKey, RendererBuilder> _builders;

  static RendererKey _key(RendererRole role, Object? type, String path) {
    switch ((role, type)) {
      case (RendererRole.workspace, 1 || 2):
        return (role, null);
      case (RendererRole.app, null):
      case (RendererRole.surface, 1000):
      case (RendererRole.panel, 10000 || 20000 || 30000):
      case (
        RendererRole.control,
        'display' ||
            'text' ||
            'number' ||
            'int64' ||
            'numeric' ||
            'json_array' ||
            'json_object' ||
            'domain_selector' ||
            'toggle' ||
            'target_kind' ||
            'datatypex' ||
            'parent_model' ||
            'parent_models' ||
            'parent_table' ||
            'parent_query' ||
            'typex_selector' ||
            'dimensional_typex_selector',
      ):
        return (role, type);
      default:
        throw FormatException('$path has no $role renderer for $type.');
    }
  }

  void validate(WorkspaceSchema schema) {
    final workspace = schema.workspace;
    _key(RendererRole.workspace, workspace.uix.i, workspace.key);
    for (final surface in schema.surfaces.values) {
      _key(RendererRole.surface, surface.uix.i, surface.key);
    }
    for (final panel in schema.panels.values) {
      _key(RendererRole.panel, panel.uix.i, panel.key);
      for (final field in panel.fields) {
        _key(RendererRole.control, field.control, '${panel.key}.${field.key}');
      }
    }
  }

  Widget render(
    RendererRole role,
    Object? type,
    Widget child, {
    UxBinding? binding,
  }) =>
      _RendererSlot(
        builder: _builders[_key(role, type, 'binding')],
        binding: binding,
        child: child,
      );
}

class _RendererSlot extends StatefulWidget {
  const _RendererSlot({
    required this.builder,
    this.binding,
    required this.child,
  });
  final RendererBuilder? builder;
  final UxBinding? binding;
  final Widget child;

  @override
  State<_RendererSlot> createState() => _RendererSlotState();
}

class _RendererSlotState extends State<_RendererSlot> {
  // Reparent a mounted editor when its host changes the wrapper hierarchy.
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final content = KeyedSubtree(key: _key, child: widget.child);
    final rendered = widget.builder?.call(context, content) ?? content;
    
    // Wrap with binding scope if provided. The builder is invoked above,
    // so overrides can access the binding from their context.
    final binding = widget.binding;
    if (binding != null) {
      return UxBindingScope(binding: binding, child: rendered);
    }
    return rendered;
  }
}
