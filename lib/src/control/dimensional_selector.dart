import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import '../localization/jux_localization_scope.dart';

import 'package:jcore/jux.dart' as jux;
import 'package:jcore/metax.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';

import 'type_catalog_builder.dart';

/// A dimensional selector for TypeX with multi-axis coordinate selection.
///
/// Supports two modes:
/// 1. Legacy mode (group 4 table types): Hardcoded 4-axis selector with parsed names
/// 2. Dimension set mode: Generic resolver-based selector with configurable styles
///
/// For dimension set mode, supports three presentation styles:
/// - dropdown: Single-choice dropdown per axis
/// - combo: Searchable combo box per axis
/// - buttons: Horizontal scrollable button row per axis
class DimensionalTypeXSelector extends StatelessWidget {
  const DimensionalTypeXSelector({
    super.key,
    required ITypeSource this.client,
    required this.group,
    required this.onChanged,
    this.value,
    this.label,
    this.enabled = true,
    this.validator,
    this.dimensionSet,
    this.dimensionStyle,
    this.dimensionPins,
    this.pinValues,
    this.pendingChoices,
    this.canApply,
  }) : _choices = null;

  /// A record panel already has the authorized catalog in its view snapshot.
  /// Keep the same resolver and apply/cancel behavior without another read.
  DimensionalTypeXSelector.bound({
    super.key,
    required jux.DimensionSet dimensionSet,
    required Map<int, String> choices,
    required this.onChanged,
    this.value,
    this.label,
    this.enabled = true,
    this.dimensionStyle,
    this.pendingChoices,
  }) : client = null,
       group = dimensionSet.typexGroup,
       dimensionSet = dimensionSet,
       _choices = Map.unmodifiable(choices),
       validator = null,
       dimensionPins = null,
       pinValues = null,
       canApply = null;

  final ITypeSource? client;
  final Map<int, String>? _choices;

  /// The currently selected TypeX ID.
  final int? value;

  /// The TypeX group to fetch.
  final int group;

  /// Callback invoked when a valid type combination is selected.
  final ValueChanged<int?> onChanged;

  /// Optional label for the form field group.
  final String? label;

  /// Whether the selectors are enabled (default: true).
  final bool enabled;

  /// Optional validator for form validation.
  final String? Function(int?)? validator;

  /// Optional dimension set definition for new resolver-based mode.
  final jux.DimensionSet? dimensionSet;

  /// Optional presentation style hint ('dropdown', 'combo', 'buttons').
  /// If null, automatically chooses based on option count.
  final String? dimensionStyle;

  /// Optional pin configuration mapping axis keys to field keys.
  final Map<String, String>? dimensionPins;

  /// Optional pin values from other fields.
  final Map<String, String>? pinValues;
  final Map<String, String>? pendingChoices;
  final bool Function()? canApply;

  @override
  Widget build(BuildContext context) {
    if (_choices case final choices?) {
      return _DimensionSetSelector(
        key: ObjectKey(dimensionSet),
        catalog: choices,
        field: this,
      );
    }
    return TypeCatalogBuilder(
      source: client!,
      group: group,
      label: label,
      dimensional: dimensionSet == null, // Legacy mode uses name filter
      builder: (entries) => dimensionSet != null
          ? _DimensionSetSelector(
              key: ValueKey((entries, dimensionSet)),
              catalog: {for (final e in entries) e.id: e.name},
              field: this,
            )
          : _Dimensions(key: ObjectKey(entries), catalog: entries, field: this),
    );
  }
}

class _Dimensions extends StatefulWidget {
  const _Dimensions({super.key, required this.catalog, required this.field});

  final List<TypeXEntry> catalog;
  final DimensionalTypeXSelector field;

  @override
  State<_Dimensions> createState() => _DimensionsState();
}

class _DimensionsState extends State<_Dimensions> {
  late final _dimensions = DimensionCatalog.fromTypeXEntries(widget.catalog);
  bool _awaitingEmittedValue = false;
  int? _emittedValue;

  String? _selectedScope;
  String? _selectedAlgorithm;
  String? _selectedDataType;
  String? _selectedStructure;

  TypeXEntry? _matchedType;

  @override
  void initState() {
    super.initState();
    _initializeFromValue();
  }

  @override
  void didUpdateWidget(_Dimensions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.field.value != widget.field.value) {
      final echo = _awaitingEmittedValue && widget.field.value == _emittedValue;
      _awaitingEmittedValue = false;
      if (!echo) _initializeFromValue();
    }
  }

  void _initializeFromValue() {
    _selectedScope = null;
    _selectedAlgorithm = null;
    _selectedDataType = null;
    _selectedStructure = null;
    _matchedType = null;
    if (widget.field.value == null) return;

    final entry = widget.catalog
        .where((e) => e.id == widget.field.value)
        .firstOrNull;
    if (entry == null) return;

    final dims = TableTypeDimensions.parse(entry.name);
    if (dims != null) {
      _selectedScope = dims.scope;
      _selectedAlgorithm = dims.algorithm;
      _selectedDataType = dims.dataType;
      _selectedStructure = dims.structure;
      _matchedType = entry;
    }
  }

  void _onDimensionChanged() {
    if (_selectedScope == null ||
        _selectedAlgorithm == null ||
        _selectedDataType == null ||
        _selectedStructure == null) {
      return;
    }

    // Find matching type in catalog
    final targetDims = TableTypeDimensions(
      scope: _selectedScope!,
      algorithm: _selectedAlgorithm!,
      dataType: _selectedDataType!,
      structure: _selectedStructure!,
    );

    final match = widget.catalog.where((entry) {
      final dims = TableTypeDimensions.parse(entry.name);
      return dims?.scope == targetDims.scope &&
          dims?.algorithm == targetDims.algorithm &&
          dims?.dataType == targetDims.dataType &&
          dims?.structure == targetDims.structure;
    }).firstOrNull;

    setState(() {
      _matchedType = match;
    });

    _emittedValue = match?.id;
    _awaitingEmittedValue = true;
    widget.field.onChanged(_emittedValue);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.field.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              widget.field.label!,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        if (widget.field.value != null &&
            _matchedType == null &&
            _selectedScope == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              resolveSharedMessage(
                context,
                'type.missing',
                fallback: 'Type {id} is unavailable in the catalog.',
                args: {'id': '${widget.field.value}'},
              ),
            ),
          ),
        _buildDimensionDropdown(
          axis: 'sync',
          label: resolveSharedMessage(
            context,
            'dimension.tableType.sync',
            fallback: 'Sync Scope',
          ),
          value: _selectedScope,
          options: _dimensions.scopes,
          onChanged: (value) {
            setState(() => _selectedScope = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          axis: 'algorithm',
          label: resolveSharedMessage(
            context,
            'dimension.tableType.algorithm',
            fallback: 'ID Generation Algorithm',
          ),
          value: _selectedAlgorithm,
          options: _dimensions.algorithms,
          onChanged: (value) {
            setState(() => _selectedAlgorithm = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          axis: 'format',
          label: resolveSharedMessage(
            context,
            'dimension.tableType.format',
            fallback: 'ID Data Type',
          ),
          value: _selectedDataType,
          options: _dimensions.dataTypes,
          onChanged: (value) {
            setState(() => _selectedDataType = value);
            _onDimensionChanged();
          },
        ),
        const SizedBox(height: 12),
        _buildDimensionDropdown(
          axis: 'structure',
          label: resolveSharedMessage(
            context,
            'dimension.tableType.structure',
            fallback: 'Table Structure',
          ),
          validator: widget.field.validator == null
              ? null
              : (_) => widget.field.validator!(_matchedType?.id),
          value: _selectedStructure,
          options: _dimensions.structures,
          onChanged: (value) {
            setState(() => _selectedStructure = value);
            _onDimensionChanged();
          },
        ),
        if (_matchedType != null) ...[
          const SizedBox(height: 16),
          _buildResultDisplay(),
        ] else if (_selectedScope != null &&
            _selectedAlgorithm != null &&
            _selectedDataType != null &&
            _selectedStructure != null) ...[
          const SizedBox(height: 16),
          _buildInvalidCombinationWarning(),
        ],
      ],
    );
  }

  Widget _buildDimensionDropdown({
    required String axis,
    required String label,
    required String? value,
    required List<DimensionOption> options,
    required ValueChanged<String?> onChanged,
    FormFieldValidator<String>? validator,
  }) {
    return DropdownButtonFormField<String>(
      key: ValueKey((axis, value)),
      validator: validator,
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: options.map((option) {
        return DropdownMenuItem<String>(
          value: option.value,
          child: Tooltip(
            message: option.description ?? '',
            child: Text(
              resolveSharedMessage(
                context,
                'dimension.tableType.$axis.option.${option.value}',
                fallback: option.label,
              ),
            ),
          ),
        );
      }).toList(),
      onChanged: widget.field.enabled ? onChanged : null,
    );
  }

  Widget _buildResultDisplay() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        border: Border.all(color: Colors.green),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
              const SizedBox(width: 8),
              Text(
                resolveSharedMessage(
                  context,
                  'type.valid',
                  fallback: 'Valid Type',
                ),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            resolveSharedMessage(
              context,
              'type.id',
              fallback: 'Type ID: {value}',
              args: {'value': '${_matchedType!.id}'},
            ),
          ),
          Text(
            resolveSharedMessage(
              context,
              'type.code',
              fallback: 'Code: {value}',
              args: {'value': _matchedType!.code},
            ),
          ),
          Text(
            resolveSharedMessage(
              context,
              'type.name',
              fallback: 'Name: {value}',
              args: {'value': _matchedType!.name},
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvalidCombinationWarning() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              resolveSharedMessage(
                context,
                'type.invalid',
                fallback: 'This combination is not available in the catalog. Please choose different dimensions.',
              ),
              style: TextStyle(color: Colors.orange.shade900),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dimension set-based selector using DimensionResolver.
class _DimensionSetSelector extends StatefulWidget {
  const _DimensionSetSelector({
    super.key,
    required this.catalog,
    required this.field,
  });

  final Map<int, String> catalog;
  final DimensionalTypeXSelector field;

  @override
  State<_DimensionSetSelector> createState() => _DimensionSetSelectorState();
}

class _DimensionSetSelectorState extends State<_DimensionSetSelector> {
  final _resolver = jux.DimensionResolver();
  final _local = <String, String>{};
  Map<String, String> get _preferences => widget.field.pendingChoices ?? _local;
  int _revision = 0;
  int? _emitted;
  int _reset = 0;

  @override
  void didUpdateWidget(_DimensionSetSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.field;
    final field = widget.field;
    if (old.value != field.value ||
        !mapEquals(old.pinValues, field.pinValues)) {
      _discard();
    }
  }

  void _discard() {
    _preferences.clear();
    _revision++;
    _reset++;
    _emitted = null;
  }

  jux.DimensionResolution _resolve() => _resolver.resolve(
    dimensionSet: widget.field.dimensionSet!,
    activeIds: widget.catalog.keys.toSet(),
    draftId: widget.field.value,
    preferences: _preferences,
    pinValues: widget.field.pinValues,
  );

  void _onAxisChanged(String axisKey, String optionKey) {
    if (!mounted || !widget.field.enabled) return;
    final i = widget.field.dimensionSet!.axes.indexWhere(
      (a) => a.key == axisKey,
    );
    if (i < 0) return;
    final current = _resolve().axes[i];
    if (current.isPinned ||
        current.isForced ||
        !current.availableOptions.contains(optionKey)) {
      return;
    }
    setState(() {
      _preferences[axisKey] = optionKey;
      _revision++;
      _emitted = null;
    });
  }

  bool _eligible(int candidate, int revision) =>
      mounted &&
      revision == _revision &&
      widget.field.enabled &&
      candidate != _emitted &&
      candidate != widget.field.value &&
      widget.field.canApply?.call() != false &&
      _resolve().resolvedId == candidate;

  void _apply(int candidate, int revision) {
    if (!_eligible(candidate, revision)) return;
    setState(() => _emitted = candidate);
    widget.field.onChanged(candidate);
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    final result = _resolve();
    final axes = field.dimensionSet!.axes;
    final missing = field.dimensionPins?.entries
        .where((pin) => field.pinValues?[pin.key] == null)
        .firstOrNull;
    final unavailable =
        field.value != null && !widget.catalog.containsKey(field.value);
    final candidate = result.resolvedId;
    final revision = _revision;
    final binding = UxBindingScope.maybeOf(context);
    final apply = candidate != null && _eligible(candidate, revision)
        ? () => _apply(candidate, revision)
        : null;
    final applyText = resolveText(
      context,
      jux.UxTextReference.single('type.apply', 'Use type'),
    );
    final cancel = resolveText(
      context,
      jux.UxTextReference.single('type.cancel', 'Cancel selection'),
    );
    void discard() {
      if (mounted && revision == _revision) setState(_discard);
    }

    return FormField<int>(
      validator: (_) => field.validator?.call(field.value),
      builder: (form) => Focus(
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent ||
              event.logicalKey != LogicalKeyboardKey.escape) {
            return KeyEventResult.ignored;
          }
          setState(_discard);
          return KeyEventResult.handled;
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (field.label != null)
              Text(field.label!, style: Theme.of(context).textTheme.titleSmall),
            if (form.hasError)
              Text(
                form.errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (unavailable)
              Text(
                resolveSharedMessage(
                  context,
                  'type.missing',
                  fallback: 'Type {id} is unavailable in the catalog.',
                  args: {'id': '${field.value}'},
                ),
              ),
            if (missing != null)
              Text(
                resolveSharedMessage(
                  context,
                  'type.first',
                  fallback: 'Choose {field} first.',
                  args: {'field': missing.value},
                ),
              )
            else if (result.catalogMismatch)
              Text(
                resolveSharedMessage(
                  context,
                  'type.mismatch',
                  fallback: 'Type catalog and dimension definitions disagree.',
                ),
              )
            else if (result.candidateCount == 0)
              Text(
                resolveSharedMessage(
                  context,
                  'type.empty',
                  fallback: 'No types match these fields.',
                ),
              )
            else ...[
              for (final (i, axis) in axes.indexed)
                if (result.axes[i].availableOptions.isNotEmpty)
                  Padding(
                    key: ValueKey(('axis', axis.key)),
                    padding: const EdgeInsets.only(top: 8),
                    child: _buildAxis(axis, result.axes[i]),
                  ),
              const SizedBox(height: 8),
              if (candidate != null)
                Text('${widget.catalog[candidate]} ($candidate)')
              else
                Text(
                  JuxLocalizationScope.of(context).formatter.matches(
                    result.candidateCount,
                    JuxLocalizationScope.localeOf(context),
                  ),
                ),
              if (_preferences.isNotEmpty && candidate != field.value)
                Text(resolveSharedMessage(context, 'type.pending')),
              if (field.enabled)
                Wrap(
                  spacing: 8,
                  children: [
                    UxAction(
                      target: binding?.target.append(['apply']),
                      text: applyText,
                      onTap: apply,
                      child: FilledButton(
                        key: const ValueKey('applyType'),
                        onPressed: apply,
                        child: Text(applyText.name),
                      ),
                    ),
                    if (_preferences.isNotEmpty)
                      UxAction(
                        target: binding?.target.append(['cancel']),
                        text: cancel,
                        onTap: discard,
                        child: TextButton(
                          onPressed: discard,
                          child: Text(cancel.name),
                        ),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAxis(
    jux.DimensionAxis definition,
    jux.AxisResolution resolution,
  ) {
    final axis = _AxisView(
      context,
      definition,
      UxBindingScope.maybeOf(context),
    );
    if (resolution.isPinned || resolution.isForced) {
      return Semantics(
        identifier: axis.target?.encoded,
        enabled: false,
        child: _buildLockedAxis(axis, resolution),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final style = definition.style ?? widget.field.dimensionStyle;
        if (style == 'combo') {
          return _AxisSearch(
            key: ValueKey((axis.key, _reset)),
            axis: axis,
            resolution: resolution,
            enabled: widget.field.enabled,
            choose: (key) => _onAxisChanged(axis.key, key),
          );
        }
        if (style == 'buttons' ||
            (style == null && _fits(axis, resolution, box.maxWidth))) {
          return Semantics(
            identifier: axis.target?.encoded,
            explicitChildNodes: true,
            child: _buildButtonsAxis(axis, resolution),
          );
        }
        return UxNativeControl(
          target: axis.target,
          text: axis.text,
          child: _buildDropdownAxis(axis, resolution),
        );
      },
    );
  }

  bool _fits(_AxisView axis, jux.AxisResolution resolution, double width) {
    if (resolution.availableOptions.length > 4) return false;
    var requiredWidth = 0.0;
    for (final option in axis.options) {
      if (!resolution.availableOptions.contains(option.key)) continue;
      requiredWidth +=
          56 +
          TextPainter.computeWidth(
            text: TextSpan(
              text: option.label,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          );
    }
    return requiredWidth <= width;
  }

  Widget _buildLockedAxis(_AxisView axisDef, jux.AxisResolution resolution) {
    final colors = Theme.of(context).colorScheme;
    final option = axisDef.options.firstWhere(
      (o) => o.key == resolution.selectedOption,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(axisDef.label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              Icon(
                resolution.isPinned ? Icons.link : Icons.lock,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  option.label,
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownAxis(_AxisView axisDef, jux.AxisResolution resolution) {
    return DropdownButtonFormField<String>(
      key: ValueKey((axisDef.key, resolution.selectedOption, _reset)),
      initialValue: resolution.selectedOption,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: axisDef.label,
        border: const OutlineInputBorder(),
      ),
      selectedItemBuilder: (context) => [
        for (final k in resolution.availableOptions)
          Text(
            axisDef.option(k).label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
      ],
      items: resolution.availableOptions.map((optKey) {
        final option = axisDef.options.firstWhere((o) => o.key == optKey);
        return DropdownMenuItem<String>(
          value: option.key,
          child: Builder(
            builder: (menu) {
              final text = resolveText(menu, option.ref);
              return UxAction(
                target: axisDef.target?.append(['option', optKey]),
                text: text,
                selected: resolution.selectedOption == optKey,
                onTap: () {
                  if (!menu.mounted || !mounted) return;
                  Navigator.pop(menu);
                  _onAxisChanged(axisDef.key, optKey);
                },
                child: Text(text.name),
              );
            },
          ),
        );
      }).toList(),
      onChanged: widget.field.enabled
          ? (value) => value != null ? _onAxisChanged(axisDef.key, value) : null
          : null,
    );
  }

  Widget _buildButtonsAxis(_AxisView axisDef, jux.AxisResolution resolution) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(axisDef.label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < resolution.availableOptions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _buildOptionButton(
                  axisDef,
                  resolution,
                  resolution.availableOptions[i],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOptionButton(
    _AxisView axisDef,
    jux.AxisResolution resolution,
    String optKey,
  ) {
    final option = axisDef.options.firstWhere((o) => o.key == optKey);
    final isSelected = resolution.selectedOption == optKey;

    return Builder(
      builder: (context) => Focus(
        canRequestFocus: false,
        onFocusChange: (focused) {
          if (focused && context.mounted) {
            Scrollable.ensureVisible(context, alignment: .5);
          }
        },
        child: UxAction(
          target: axisDef.target?.append(['option', optKey]),
          text: option.text,
          selected: isSelected,
          onTap: widget.field.enabled
              ? () {
                  if (!isSelected) _onAxisChanged(axisDef.key, optKey);
                }
              : null,
          child: ChoiceChip(
            key: ValueKey(('choice', axisDef.key, optKey)),
            label: Text(option.label),
            selected: isSelected,
            onSelected: widget.field.enabled
                ? (selected) {
                    if (selected) _onAxisChanged(axisDef.key, optKey);
                  }
                : null,
          ),
        ),
      ),
    );
  }
}

/// Presentation only. The resolver and widget keys still use the raw catalog.
class _AxisView {
  _AxisView(BuildContext context, jux.DimensionAxis axis, UxBinding? binding)
    : key = axis.key,
      target = binding?.target.append(['axis', axis.key]),
      text = binding?.dimensionSet == null
          ? ResolvedText(name: axis.label)
          : resolveText(context, axis.textReference(binding!.dimensionSet!)) {
    for (final o in axis.options) {
      final ref = binding?.dimensionSet == null
          ? jux.UxTextReference.derived(null, o.label, [
              ['option', o.key],
            ])
          : o.textReference(dimensionSet: binding!.dimensionSet!, axisKey: key);
      final text = resolveText(context, ref);
      options.add((key: o.key, label: text.name, ref: ref, text: text));
    }
  }
  final String key;
  final jux.UxTargetPath? target;
  final ResolvedText text;
  String get label => text.name;
  final options =
      <
        ({String key, String label, jux.UxTextReference ref, ResolvedText text})
      >[];
  _Option option(String key) => options.firstWhere((o) => o.key == key);
}

typedef _Option = ({
  String key,
  String label,
  jux.UxTextReference ref,
  ResolvedText text,
});

/// Filter the current localized view, without replacing an active query.
class _AxisSearch extends StatefulWidget {
  const _AxisSearch({
    super.key,
    required this.axis,
    required this.resolution,
    required this.enabled,
    required this.choose,
  });
  final _AxisView axis;
  final jux.AxisResolution resolution;
  final bool enabled;
  final ValueChanged<String> choose;
  @override
  State<_AxisSearch> createState() => _AxisSearchState();
}

class _AxisSearchState extends State<_AxisSearch> {
  String get selected => widget.resolution.selectedOption == null
      ? ''
      : widget.axis.option(widget.resolution.selectedOption!).label;
  late final controller = TextEditingController(text: selected);
  final node = FocusNode();
  String? query;
  int highlight = 0;
  @override
  void didUpdateWidget(_AxisSearch old) {
    super.didUpdateWidget(old);
    if (old.resolution.selectedOption != widget.resolution.selectedOption ||
        !widget.enabled) {
      query = null;
    }
    if (query == null && controller.text != selected) {
      final nextText = selected;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || query != null || selected != nextText) return;
        if (controller.text != nextText) controller.text = nextText;
      });
    }
  }

  @override
  void dispose() {
    node.dispose();
    controller.dispose();
    super.dispose();
  }

  void close() {
    if (!mounted) return;
    setState(() {
      query = null;
      controller.text = selected;
    });
  }

  void choose(String key) {
    if (!mounted || !widget.enabled) return;
    node.unfocus();
    close();
    widget.choose(key);
  }

  @override
  Widget build(BuildContext context) {
    final axis = widget.axis;
    final matches = [
      for (final key in widget.resolution.availableOptions)
        if (axis
            .option(key)
            .label
            .toLowerCase()
            .contains(query?.toLowerCase() ?? ''))
          axis.option(key),
    ];
    final active = matches.isEmpty ? 0 : highlight % matches.length;
    return Focus(
      canRequestFocus: false,
      onFocusChange: (focus) {
        if (!focus) close();
      },
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.escape && query != null) {
          close();
          node.unfocus();
        } else if (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.arrowUp) {
          setState(() {
            query ??= '';
            highlight += key == LogicalKeyboardKey.arrowDown ? 1 : -1;
          });
        } else if ((key == LogicalKeyboardKey.enter ||
                key == LogicalKeyboardKey.numpadEnter) &&
            matches.isNotEmpty) {
          choose(matches[active].key);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          UxNativeControl(
            target: axis.target,
            text: axis.text,
            child: TextFormField(
              controller: controller,
              focusNode: node,
              enabled: widget.enabled,
              onTap: () => setState(() {
                query ??= '';
              }),
              onChanged: (v) => setState(() {
                query = v;
                highlight = 0;
              }),
              decoration: InputDecoration(
                labelText: axis.label,
                border: const OutlineInputBorder(),
                suffixIcon: const Icon(Icons.arrow_drop_down),
              ),
            ),
          ),
          if (query != null) ...[
            Text(
              JuxLocalizationScope.of(context).formatter.matches(
                matches.length,
                JuxLocalizationScope.localeOf(context),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 192),
              child: ListView(
                shrinkWrap: true,
                primary: false,
                children: [
                  for (final (i, o) in matches.indexed)
                    UxAction(
                      target: axis.target?.append(['option', o.key]),
                      text: o.text,
                      selected: o.key == widget.resolution.selectedOption,
                      onTap: () => choose(o.key),
                      child: ListTile(
                        title: Text(o.label),
                        selected: i == active,
                        onTap: () => choose(o.key),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
