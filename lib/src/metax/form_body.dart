import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';

import '../jux/panelx/panel_top_bar.dart';
import 'dimensional_selector.dart';
import 'domain_selector.dart';
import 'typex_selector.dart';

/// Renders the scrolling fields of a MetaX form from a read-only projection.
///
/// The panel supplies the surrounding [Form], validates it before Save, and
/// keys this body by edit visit. The Surface retains the draft across rebuilds.
class MetaXFormBody extends StatelessWidget {
  const MetaXFormBody({
    super.key,
    required this.panel,
    required this.record,
    required this.client,
    required this.channelId,
    required this.onChanged,
  });

  final jux.PanelDef panel;
  final Map<String, dynamic> record;
  final MetaXDataSource client;
  final int? channelId;
  final void Function(String field, Object? value) onChanged;

  /// An incomplete table type cannot be submitted as an explicit null.
  static bool canSave(jux.PanelDef panel, Map<String, dynamic> record) =>
      !panel.fields.any(
        (field) =>
            field.control == 'dimensional_typex_selector' &&
            !field.readOnly &&
            record[field.key] == null,
      );

  @override
  Widget build(BuildContext context) {
    final id = record['i'];
    final allowCode = FieldRules.shouldSendField(
      'c',
      modelCode: panel.dataSchemaRef,
      isUpdate: id != null && id != 0 && id != BigInt.zero,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final field in panel.fields)
            if (field.key != 'c' || field.readOnly || allowCode)
              Padding(
                key: ValueKey((field.key, field.control)),
                padding: const EdgeInsets.only(bottom: 16),
                child: _control(field),
              ),
        ],
      ),
    );
  }

  Widget _control(jux.FieldBinding field) {
    final value = record[field.key];
    void update(Object? next) => onChanged(field.key, next);
    if (field.key == 'dxi' && field.control != 'display') {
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
      case 'dimensional_typex_selector' when field.key == 'ttx':
        return DimensionalTypeXSelector(
          client: client,
          group: 4,
          value: _selectorInt(value),
          label: field.label,
          enabled: !field.readOnly,
          onChanged: update,
          validator: field.readOnly
              ? null
              : (id) => id == null ? 'Choose a valid table type.' : null,
        );
      case 'typex_selector' when field.key == 'mtx' || field.key == 'ttx':
        return TypeXSelector(
          client: client,
          group: field.key == 'mtx' ? 6 : 4,
          value: _selectorInt(value),
          label: field.label,
          enabled: !field.readOnly,
          showId: false,
          onChanged: update,
        );
      case 'toggle':
        return SwitchListTile(
          title: Text(field.label),
          value: value == 1 || value == BigInt.one || value == true,
          onChanged: field.readOnly
              ? null
              : (enabled) => update(enabled ? 1 : 0),
        );
      case 'display' || 'text' || 'number' || 'int64' || 'numeric':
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
  late final _controller = TextEditingController(
    text: widget.value?.toString(),
  );

  @override
  void didUpdateWidget(_Input oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = widget.value?.toString() ?? '';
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
      return (value: parseMetaXInput(widget.field.control, input), error: null);
    } on FormatException {
      final message = switch (widget.field.control) {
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
      validator: locked || !numeric
          ? null
          : (input) => _parse(input ?? '').error,
      onChanged: locked
          ? null
          : (input) {
              final parsed = _parse(input);
              if (parsed.error == null) widget.onChanged(parsed.value);
            },
    );
  }
}

/// Adapter for existing [jux.ComposedViewModel] consumers of the form builder.
/// New Surface renderers embed [MetaXFormBody] in their own Panel.
Widget buildMetaXFormPanel(
  BuildContext context,
  jux.PanelDef viewDef,
  jux.ViewModel viewModel,
  MetaXDataSource client, {
  int? channelId,
  VoidCallback? onSave,
  VoidCallback? onCancel,
  VoidCallback? onBack,
}) {
  if (viewModel is! jux.ComposedViewModel) {
    return const Center(child: Text('No record selected'));
  }
  final record = viewModel.draftRecord ?? viewModel.selectedRecord;
  if (record == null) return const Center(child: Text('No record selected'));
  return Form(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelTopBar(title: viewDef.title),
        SizedBox(
          height: 60,
          child: Builder(
            builder: (context) => ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final command in viewDef.commands)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: ElevatedButton(
                      onPressed: switch (command.command) {
                        'save'
                            when onSave != null &&
                                MetaXFormBody.canSave(viewDef, record) =>
                          () {
                            if (Form.of(context).validate()) onSave();
                          },
                        'cancel' => onCancel,
                        'back' => onBack,
                        _ => null,
                      },
                      child: Text(command.label),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: MetaXFormBody(
            key: ValueKey((viewDef.key, record['i'])),
            panel: viewDef,
            record: record,
            client: client,
            channelId: channelId,
            onChanged: viewModel.updateDraft,
          ),
        ),
      ],
    ),
  );
}
