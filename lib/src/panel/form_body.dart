import 'dart:convert';

import 'package:jcore/jux.dart' as jux;
import 'package:jcore/data.dart' show DataTypeRegistry;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../layout/bar_layout.dart';
import '../renderer/renderer_registry.dart';
import '../control/dimensional_selector.dart';
import '../control/domain_selector.dart';
import '../control/typex_selector.dart';

/// Renders the scrolling fields of a MetaX form from a read-only projection.
///
/// The panel supplies the surrounding [Form], validates it before Save, and
/// keys this body by edit visit. The Surface retains the draft across rebuilds.
class FormBody extends StatelessWidget {
  const FormBody({
    super.key,
    required this.panel,
    required this.record,
    required this.client,
    required this.channelId,
    required this.onChanged,
    this.isSaving = false,
    this.registry = const RendererRegistry.defaults(),
    this.bindField,
    this.dimensionSets = const {},
  });

  final RendererRegistry registry;
  final Widget Function(
    String code,
    Widget Function(Map<String, dynamic>) build,
  )?
  bindField;
  final jux.PanelDef panel;
  final Map<String, dynamic> record;
  final IWorkspaceData client;
  final int? channelId;
  final bool isSaving;
  final void Function(String field, Object? value) onChanged;

  /// Optional dimension sets for dimensional_typex_selector controls.
  final Map<String, jux.DimensionSet> dimensionSets;

  /// An incomplete table type cannot be submitted as an explicit null.
  /// For QueryX, both target_kind and qtx must be set before saving.
  static bool canSave(jux.PanelDef panel, Map<String, dynamic> record) {
    // Check all dimensional_typex_selector fields are non-null
    final hasPendingTypeX = panel.fields.any(
      (field) =>
          field.control == 'dimensional_typex_selector' &&
          field.canEdit(recordId: record['i']) &&
          record[field.key] == null,
    );
    if (hasPendingTypeX) return false;

    // For QueryX, enforce that qtx is compatible with target_kind
    // by requiring both to be set
    if (panel.dataSchemaRef == 'queryx') {
      final targetKindField = panel.fields
          .where((f) => f.key == 'target_kind')
          .firstOrNull;
      final qtxField = panel.fields
          .where((f) => f.key == 'qtx')
          .firstOrNull;

      if (targetKindField != null &&
          qtxField != null &&
          targetKindField.canEdit(recordId: record['i']) &&
          qtxField.canEdit(recordId: record['i'])) {
        // Both fields exist and are editable
        // Block saving if either is null, ensuring qtx is reselected
        // after target_kind changes
        if (record['target_kind'] == null || record['qtx'] == null) {
          return false;
        }
      }
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    final id = record['i'];
    final allowCode = FieldRules.shouldSendField(
      'c',
      modelCode: panel.dataSchemaRef,
      isUpdate: id != null && id != 0 && id != BigInt.zero,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 16, bottom: 88),
      child: BarLayout(
        children: [
          for (final field in panel.fields)
            if (field.key != 'c' || field.readOnly || allowCode)
              BarItem(
                bar: field.bar,
                child: Padding(
                  key: ValueKey((field.key, field.control)),
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _field(field),
                ),
              ),
        ],
      ),
    );
  }

  Widget _field(jux.FieldBinding field) {
    Widget build(Map<String, dynamic> projection) => registry.render(
      RendererRole.control,
      field.control,
      _control(field, projection),
    );
    return bindField?.call(field.key, build) ?? build(record);
  }

  Widget _control(jux.FieldBinding field, Map<String, dynamic> record) {
    final value = record[field.key];
    void update(Object? next) => onChanged(field.key, next);
    if (field.createOnly &&
        !field.canEdit(recordId: record['i'], saving: isSaving)) {
      // The persisted ID remains visible even if the owner is no longer
      // available in the active choices. No lookup can block unrelated edits.
      return InputDecorator(
        decoration: InputDecoration(
          labelText: field.label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.lock_outline),
        ),
        child: SelectableText(value?.toString() ?? ''),
      );
    }
    if (field.key == 'dxi' && field.control != 'display') {
      if (client case JuxWindow(domain: final domain?)) {
        return TextFormField(
          initialValue: domain.name,
          readOnly: true,
          decoration: const InputDecoration(
            labelText: 'Domain',
            border: OutlineInputBorder(),
          ),
        );
      }
      return DomainSelector(
        client: client,
        value: _selectorInt(value),
        label: field.label,
        channelId: channelId,
        readOnly: field.readOnly,
        onChanged: update,
      );
    }
    switch (field.control) {
      case 'datatypex' ||
          'parent_model' ||
          'parent_models' ||
          'parent_table' ||
          'parent_query':
        final lookups = client;
        if (lookups is! IAuthoringLookups) {
          return Text('Lookup unavailable for ${field.label}.');
        }
        return _MetadataPicker(
          key: ValueKey((field.key, field.control)),
          source: lookups as IAuthoringLookups,
          kind: field.control,
          label: field.label,
          value: value,
          requiredValue:
              field.key == 'mxi' || field.key == 'txi' || field.key == 'dt',
          excludeId:
              field.control == 'parent_query' ||
                  field.control == 'parent_models'
              ? record['i']
              : null,
          enabled: !field.readOnly,
          onChanged: update,
        );
      case 'dimensional_typex_selector':
        // Version 3: Check if field has dimension set binding
        final dimSetName = field.dimensionSet;
        final dimSet = dimSetName != null ? dimensionSets[dimSetName] : null;

        // Collect pin values from record
        Map<String, String>? pinValues;
        if (field.dimensionPins != null && field.dimensionPins!.isNotEmpty) {
          pinValues = {};
          for (final entry in field.dimensionPins!.entries) {
            final axisKey = entry.key;
            final fieldKey = entry.value;
            final value = record[fieldKey];
            if (value != null && value is String) {
              pinValues[axisKey] = value;
            }
          }
        }

        // Determine group: from dimension set or legacy field-specific
        final group = dimSet?.typexGroup ?? (field.key == 'ttx' ? 4 : 0);

        return DimensionalTypeXSelector(
          key: ValueKey((field.key, 'typex_selector')),
          client: client,
          group: group,
          value: _selectorInt(value),
          label: field.label,
          enabled: !field.readOnly,
          onChanged: update,
          validator: field.readOnly
              ? null
              : (id) => id == null ? 'Choose a valid type.' : null,
          dimensionSet: dimSet,
          dimensionStyle: field.dimensionStyle,
          dimensionPins: field.dimensionPins,
          pinValues: pinValues,
        );
      case 'typex_selector':
        final group = switch (field.key) {
          'mtx' => 6,
          'ttx' => 4,
          'ctx' => 5,
          'ftx' => 7,
          'qtx' => 8,
          _ => throw FormatException('No TypeX group for ${field.key}.'),
        };
        return TypeXSelector(
          client: client,
          group: group,
          value: _selectorInt(value),
          label: field.label,
          enabled: !field.readOnly,
          showId: false,
          onChanged: update,
          validator: (id) => id == null ? 'Choose a type.' : null,
        );
      case 'target_kind':
        return DropdownButtonFormField<String>(
          initialValue: value as String?,
          decoration: InputDecoration(
            labelText: field.label,
            border: const OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'system', child: Text('System')),
            DropdownMenuItem(value: 'table', child: Text('Table')),
            DropdownMenuItem(value: 'model', child: Text('Model')),
          ],
          validator: (value) => value == null ? 'Choose a target.' : null,
          onChanged: field.readOnly
              ? null
              : (value) {
                  update(value);
                  if (value != 'table') {
                    onChanged('table_id', null);
                  }
                  if (value != 'model') {
                    onChanged('model_id', null);
                  }
                },
        );
      case 'toggle':
        return SwitchListTile(
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(field.label),
          value:
              value == 1 ||
              value == BigInt.one ||
              value == true ||
              (field.key == 'a' && value == null && record['i'] == 0),
          onChanged: field.readOnly
              ? null
              : (enabled) => update(enabled ? 1 : 0),
        );
      case 'display' ||
          'text' ||
          'number' ||
          'int64' ||
          'numeric' ||
          'json_array' ||
          'json_object':
        return _Input(field: field, value: value, onChanged: update);
      default:
        throw FormatException(
          'Unsupported control ${field.control} for ${panel.key}.${field.key}.',
        );
    }
  }
}

int? _selectorInt(Object? value) => switch (value) {
  int() => value,
  BigInt() when value.isValidInt => value.toInt(),
  _ => null,
};

String _encodeJsonValue(Object? value) {
  if (value is BigInt) return value.toString();
  if (value is List) return '[${value.map(_encodeJsonValue).join(',')}]';
  if (value is Map<String, dynamic>) {
    return '{${value.entries.map((entry) => '${jsonEncode(entry.key)}:${_encodeJsonValue(entry.value)}').join(',')}}';
  }
  return jsonEncode(value);
}

class _Input extends StatefulWidget {
  const _Input({
    required this.field,
    required this.value,
    required this.onChanged,
  });

  final jux.FieldBinding field;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  @override
  State<_Input> createState() => _InputState();
}

class _InputState extends State<_Input> {
  late final _controller = TextEditingController(text: _display(widget.value));

  String _display(Object? value) {
    if (value == null) return '';
    if (widget.field.control == 'json_array' ||
        widget.field.control == 'json_object') {
      return _encodeJsonValue(value);
    }
    return value.toString();
  }

  @override
  void didUpdateWidget(_Input oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = _display(widget.value);
    if (oldWidget.value?.toString() == widget.value?.toString() ||
        _controller.text == incoming) {
      return;
    }
    // Preserve composition, caret and intermediate decimal syntax as the
    // controller echoes our own typed edits. Apply external replacements.
    final current = _parse(_controller.text);
    if (current.error == null &&
        current.value?.toString() == widget.value?.toString()) {
      return;
    }
    _controller.value = TextEditingValue(
      text: incoming,
      selection: TextSelection.collapsed(offset: incoming.length),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ({Object? value, String? error}) _parse(String input) {
    try {
      if (widget.field.control == 'json_array' ||
          widget.field.control == 'json_object') {
        if (input.trim().isEmpty) {
          return widget.value == null
              ? (value: null, error: null)
              : (value: null, error: 'Enter valid JSON.');
        }
        final value = jsonDecode(input);
        if (widget.field.control == 'json_array' &&
            (value is! List ||
                value.any((item) => item is! int || item <= 0))) {
          return (value: null, error: 'Enter an array of positive IDs.');
        }
        if (widget.field.control == 'json_object' &&
            value is! Map<String, dynamic>) {
          return (value: null, error: 'Enter a JSON object.');
        }
        return (value: value, error: null);
      }
      return (value: parseFieldInput(widget.field.control, input), error: null);
    } on FormatException {
      final message = switch (widget.field.control) {
        'json_array' || 'json_object' => 'Enter valid JSON.',
        'int64' => 'Enter a signed 64-bit integer.',
        'numeric' => 'Enter a decimal number.',
        _ => 'Enter a whole number.',
      };
      return (value: null, error: message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    final locked = field.readOnly || field.control == 'display';
    final numeric = const {
      'number',
      'int64',
      'numeric',
    }.contains(field.control);
    final structured =
        field.control == 'json_array' || field.control == 'json_object';
    return TextFormField(
      controller: _controller,
      decoration: InputDecoration(
        labelText: field.label,
        border: const OutlineInputBorder(),
      ),
      readOnly: locked,
      keyboardType: numeric
          ? TextInputType.numberWithOptions(
              signed: true,
              decimal: field.control == 'numeric',
            )
          : TextInputType.text,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: locked
          ? null
          : (input) {
              final text = input ?? '';
              if (field.key == 'n' && text.trim().isEmpty) {
                return 'Enter a name.';
              }
              if ((field.key == 'mxi' ||
                      field.key == 'txi' ||
                      field.key == 'dt') &&
                  text.trim().isEmpty) {
                return 'Enter ${field.label.toLowerCase()}.';
              }
              return numeric || structured ? _parse(text).error : null;
            },
      onChanged: locked
          ? null
          : (input) {
              final parsed = _parse(input);
              if (parsed.error == null) widget.onChanged(parsed.value);
            },
    );
  }
}

class _MetadataPicker extends StatefulWidget {
  const _MetadataPicker({
    super.key,
    required this.source,
    required this.kind,
    required this.label,
    required this.value,
    required this.requiredValue,
    required this.enabled,
    required this.onChanged,
    this.excludeId,
  });
  final IAuthoringLookups source;
  final String kind;
  final String label;
  final Object? value;
  final Object? excludeId;
  final bool requiredValue;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

  @override
  State<_MetadataPicker> createState() => _MetadataPickerState();
}

class _MetadataPickerState extends State<_MetadataPicker> {
  late Future<List<({Object id, String name})>> _choices = _load();

  String _typeName(int id) {
    final base = DataTypeRegistry.nameOf(id);
    if (base != null) return base;
    final text = DataTypeRegistry.decodeText(id);
    if (text != null) return 'TEXT($text)';
    final number = DataTypeRegistry.decodeNumeric(id);
    if (number != null && number.precision != null) {
      return 'NUMERIC(${number.precision},${number.scale})';
    }
    return 'Data type $id';
  }

  Future<List<({Object id, String name})>> _load() async {
    if (widget.kind == 'datatypex') {
      return [
        for (final id in await widget.source.getDataTypeIds())
          (id: id, name: _typeName(id)),
      ];
    }
    return widget.source.getParentChoices(
      widget.kind == 'parent_models'
          ? 'model'
          : widget.kind.substring('parent_'.length),
      excludeId: widget.kind == 'parent_models' ? widget.excludeId : null,
    );
  }

  @override
  void didUpdateWidget(covariant _MetadataPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source || oldWidget.kind != widget.kind) {
      _choices = _load();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _choices,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return FormField<Object>(
          initialValue: widget.value,
          validator: (_) =>
              widget.requiredValue ||
                  (widget.value != null && '${widget.value}' != '0')
              ? 'Wait for ${widget.label.toLowerCase()} choices.'
              : null,
          builder: (field) => ListTile(
            title: Text(widget.label),
            subtitle: Text(
              field.errorText ??
                  (snapshot.hasError
                      ? 'Could not load choices.'
                      : 'Loading choices…'),
            ),
            trailing: snapshot.hasError
                ? IconButton(
                    tooltip: 'Retry',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => setState(() => _choices = _load()),
                  )
                : const CircularProgressIndicator(),
          ),
        );
      }
      final choices = snapshot.data!
          .where(
            (item) =>
                widget.excludeId == null ||
                '${item.id}' != '${widget.excludeId}',
          )
          .toList();
      return FormField<Object>(
        key: ValueKey((widget.kind, widget.value?.toString())),
        initialValue: widget.value,
        validator: (value) =>
            widget.requiredValue &&
                !choices.any((item) => '${item.id}' == '$value')
            ? 'Choose ${widget.label.toLowerCase()}.'
            : null,
        builder: (field) {
          final multiple = widget.kind == 'parent_models';
          final selectedIds = multiple && field.value is Iterable
              ? (field.value as Iterable).whereType<Object>().toList()
              : <Object>[];
          final selected = choices
              .where((item) => '${item.id}' == '${field.value}')
              .firstOrNull;
          final root =
              widget.kind == 'parent_query' &&
              (field.value == null || '${field.value}' == '0');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton(
                key: ValueKey('choose.${widget.kind}.${widget.label}'),
                onPressed: !widget.enabled
                    ? null
                    : () async {
                        var search = '';
                        final chosen = await showDialog<({Object id, String name})>(
                          context: context,
                          builder: (context) => StatefulBuilder(
                            builder: (context, setDialogState) {
                              final matches = choices
                                  .where(
                                    (choice) =>
                                        choice.name.toLowerCase().contains(
                                          search.toLowerCase(),
                                        ) ||
                                        '${choice.id}'.contains(search),
                                  )
                                  .take(100)
                                  .toList();
                              return AlertDialog(
                                title: Text('Choose ${widget.label}'),
                                content: SizedBox(
                                  width: 440,
                                  height: 480,
                                  child: Column(
                                    children: [
                                      TextField(
                                        autofocus: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Search name or ID',
                                        ),
                                        onChanged: (text) => setDialogState(
                                          () => search = text.trim(),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Expanded(
                                        child: ListView.builder(
                                          itemCount: matches.length,
                                          itemBuilder: (context, index) {
                                            final choice = matches[index];
                                            return ListTile(
                                              key: ValueKey(
                                                'choice.${widget.kind}.${choice.id}',
                                              ),
                                              title: Text(choice.name),
                                              subtitle: Text('${choice.id}'),
                                              onTap: () => Navigator.pop(
                                                context,
                                                choice,
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                      if (matches.length == 100)
                                        const Text(
                                          'Refine your search to see more.',
                                        ),
                                    ],
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Cancel'),
                                  ),
                                ],
                              );
                            },
                          ),
                        );
                        if (chosen != null && context.mounted) {
                          final value = multiple
                              ? <Object>[
                                  ...selectedIds.where(
                                    (id) => '$id' != '${chosen.id}',
                                  ),
                                  chosen.id,
                                ]
                              : chosen.id;
                          field.didChange(value);
                          widget.onChanged(value);
                        }
                      },
                child: Text(
                  '${widget.label}: ${multiple
                      ? "${selectedIds.length} selected"
                      : root
                      ? "Root"
                      : selected == null
                      ? field.value == null
                            ? "Choose"
                            : "Unavailable (${field.value})"
                      : "${selected.name} (${selected.id})"}',
                ),
              ),
              if (multiple)
                Wrap(
                  spacing: 8,
                  children: [
                    for (final id in selectedIds)
                      InputChip(
                        label: Text(
                          choices
                                  .where((item) => '${item.id}' == '$id')
                                  .firstOrNull
                                  ?.name ??
                              'Unavailable ($id)',
                        ),
                        onDeleted: !widget.enabled
                            ? null
                            : () {
                                final value = selectedIds
                                    .where((item) => '$item' != '$id')
                                    .toList();
                                field.didChange(value);
                                widget.onChanged(value);
                              },
                      ),
                  ],
                ),
              if (!widget.requiredValue &&
                  !multiple &&
                  !root &&
                  widget.enabled &&
                  field.value != null)
                TextButton(
                  onPressed: () {
                    final value = widget.kind == 'parent_query' ? 0 : null;
                    field.didChange(value);
                    widget.onChanged(value);
                  },
                  child: Text(
                    widget.kind == 'parent_query' ? 'Use root' : 'Clear',
                  ),
                ),
              if (field.hasError)
                Text(
                  field.errorText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          );
        },
      );
    },
  );
}
