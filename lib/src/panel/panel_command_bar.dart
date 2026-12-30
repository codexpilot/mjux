import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
import '../localization/ux_binding.dart';
import '../renderer/panel_renderer.dart';
import 'action_bar.dart';

/// The host reserves the row even if the placement has no current commands.
class PanelCommandBar extends StatelessWidget {
  const PanelCommandBar({
    super.key,
    required this.view,
    required this.emit,
    this.collectionView,
    this.resolution,
    this.currentPreference,
    this.onViewPreferenceChanged,
  }) : config = null,
       _commands = null,
       _panelKey = null,
       _onCommand = null,
       _isEnabled = null,
       _showBack = false,
       _onBack = null;

  /// Factory for direct command usage (RecordPanel pattern).
  const PanelCommandBar.fromCommands({
    super.key,
    required String this._panelKey,
    this.config,
    required List<CommandDef> this._commands,
    required ValueChanged<String> this._onCommand,
    this._isEnabled,
    this._showBack = false,
    this._onBack,
    this.collectionView,
    this.resolution,
    this.currentPreference,
    this.onViewPreferenceChanged,
  }) : view = null,
       emit = null;

  final PanelActionBarConfig? config;
  final PanelView? view;
  final ValueChanged<RendererEvent>? emit;

  // Direct command mode fields
  final String? _panelKey;
  final List<CommandDef>? _commands;
  final ValueChanged<String>? _onCommand;
  final bool Function(String)? _isEnabled;
  final bool _showBack;
  final VoidCallback? _onBack;

  /// Optional collection view configuration for view mode selector.
  final CollectionView? collectionView;

  /// Current layout resolution for auto mode display.
  final CollectionLayoutResolution? resolution;

  /// Current view preference ('auto' or mode integer).
  final Object? currentPreference;

  /// Callback when user changes view preference.
  final ValueChanged<Object>? onViewPreferenceChanged;

  bool get _shouldShowViewSelector =>
      collectionView != null &&
      resolution != null &&
      collectionView!.modes.length > 1 &&
      onViewPreferenceChanged != null;

  bool get _isDirectMode => view == null;

  String _modeName(BuildContext context, int mode) {
    final base = CollectionViewMode.name(mode);
    return resolveSharedMessage(
      context,
      'collection.${base.toLowerCase()}',
      fallback: base,
    );
  }

  String _autoLabel(BuildContext context, int mode) => resolveSharedMessage(
    context,
    'collection.auto',
    fallback: 'Auto ({mode})',
    args: {'mode': _modeName(context, mode)},
  );

  IconData _modeIcon(int mode) => switch (mode) {
    1 => Icons.view_list,
    2 => Icons.grid_view,
    3 => Icons.table_chart,
    _ => Icons.view_list,
  };

  Widget _buildViewSelector(BuildContext context, double availableWidth) {
    final cv = collectionView!;
    final res = resolution!;
    final preference = currentPreference ?? cv.defaultMode;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final useIconsOnly = availableWidth < 480 * scale;

    // Popup menu for very narrow widths (or when constrained by commands)
    if (availableWidth < (cv.modes.length + 1) * 64.0) {
      return PopupMenuButton<Object>(
        key: const ValueKey('collection.mode'),
        tooltip: resolveSharedMessage(
          context,
          'collection.view',
          fallback: 'Collection view',
        ),
        icon: Icon(
          preference == 'auto' ? Icons.auto_mode : _modeIcon(res.mode),
        ),
        onSelected: onViewPreferenceChanged,
        itemBuilder: (_) => [
          for (final mode in <Object>['auto', ...cv.modes])
            CheckedPopupMenuItem<Object>(
              value: mode,
              checked: preference == mode,
              child: Text(
                mode == 'auto'
                    ? _autoLabel(context, res.mode)
                    : _modeName(context, mode as int),
              ),
            ),
        ],
      );
    }

    // Segmented button for wider layouts
    final segments = <ButtonSegment<Object>>[];

    segments.add(
      ButtonSegment<Object>(
        value: 'auto',
        icon: const Icon(Icons.auto_mode, size: 18),
        label: useIconsOnly ? null : Text(_autoLabel(context, res.mode)),
        tooltip: _autoLabel(context, res.mode),
      ),
    );

    for (final mode in cv.modes) {
      segments.add(
        ButtonSegment<Object>(
          value: mode,
          icon: Icon(_modeIcon(mode), size: 18),
          label: useIconsOnly ? null : Text(_modeName(context, mode)),
          tooltip: _modeName(context, mode),
        ),
      );
    }

    return SegmentedButton<Object>(
      segments: segments,
      selected: {preference},
      onSelectionChanged: (selected) {
        if (selected.isNotEmpty) {
          onViewPreferenceChanged?.call(selected.first);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isDirectMode) {
      return _buildDirect(context);
    } else {
      return _buildFromView(context);
    }
  }

  Widget _buildFromView(BuildContext context) =>
      ActionBar(view: view!, emit: emit!);

  // Build from raw commands (RecordPanel pattern)
  Widget _buildDirect(BuildContext context) {
    const back = CommandDef(
      command: 'back',
      textKey: 'command.back',
      label: 'Back',
    );
    final commands = [if (_showBack) back, ..._commands!];
    final hasViewSelector = _shouldShowViewSelector;
    if (commands.isEmpty && !hasViewSelector) return const SizedBox(height: 50);

    final parent = UxBindingScope.maybeOf(context)?.target;
    UxTargetPath? path(CommandDef c) => parent?.append(['command', c.command]);
    final labels = {
      for (final c in commands)
        c: resolveText(context, c.textReference(panelKey: _panelKey!)),
    };
    bool enabled(String code) => _isEnabled?.call(code) ?? true;
    void invoke(String code) {
      // A popup can stay open while the host changes permissions or starts a save.
      if (!commands.any((c) => c.command == code) || !enabled(code)) return;
      if (code == 'back' && _onBack != null) {
        _onBack();
      } else {
        _onCommand!(code);
      }
    }

    if (config case final policy?) {
      PanelControl control(CommandDef command) {
        final name = command.command;
        final text = labels[command]!;
        final onTap = enabled(name) ? () => invoke(name) : null;
        final icon = switch (name) {
          'back' => Icons.arrow_back,
          'refresh' => Icons.refresh,
          'edit' => Icons.edit_outlined,
          'create' => Icons.add,
          'related' => Icons.account_tree_outlined,
          'cancel' => Icons.close,
          'save' => Icons.check,
          _ => Icons.play_arrow_outlined,
        };
        return (
          label: text.name,
          button: UxAction(
            target: path(command),
            text: text,
            onTap: onTap,
            child: IconButton(
              key: ValueKey('$_panelKey-$name'),
              tooltip: text.tooltip ?? text.name,
              icon: Icon(icon, size: 20),
              onPressed: onTap,
            ),
          ),
        );
      }

      final primary = commands
          .where((c) => c.command == 'save' || c.command == 'edit')
          .firstOrNull;
      final preference = currentPreference ?? collectionView?.defaultMode;
      return ActionStrip(
        panel: _panelKey!,
        showLabels: policy.showLabels,
        pinPrimary: primary != null,
        controls: [
          for (final c in commands)
            if (c.command == 'refresh') control(c),
          if (hasViewSelector)
            collectionViewControl<Object>(
              context,
              panel: _panelKey,
              key: const ValueKey('collection.mode'),
              modes: collectionView!.modes,
              preference: preference is int ? preference : null,
              value: (mode) => mode ?? 'auto',
              onSelected: onViewPreferenceChanged!,
            ),
          for (final c in commands)
            if (c.command != 'refresh' && c != primary) control(c),
          if (primary != null) control(primary),
        ],
      );
    }

    const target = 48.0, padding = 12.0, icon = 20.0, gap = 6.0;
    final style = Theme.of(context).textTheme.labelLarge!;
    final sizes = <CommandDef, Size>{};
    for (final c in commands) {
      final painter = TextPainter(
        text: TextSpan(text: labels[c]!.name, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      sizes[c] = Size(
        padding * 2 + icon + gap + painter.width.ceilToDouble(),
        painter.height,
      );
      painter.dispose();
    }

    return SizedBox(
      height: target,
      child: LayoutBuilder(
        builder: (context, box) {
          final available = box.maxWidth - (hasViewSelector ? target : 0);
          final direct = commands.toList();
          var compactBack = false;
          bool fits() {
            var width = direct.length == commands.length ? 0.0 : target;
            for (final c in direct) {
              if (compactBack && c.command == 'back') {
                width += target;
              } else {
                if (sizes[c]!.height > box.maxHeight) return false;
                width += sizes[c]!.width;
              }
            }
            return width <= available;
          }

          // Keep Back and Save visible first, then preserve declaration order
          // within both the bar and the menu.
          while (direct.isNotEmpty && !fits()) {
            final index = direct.lastIndexWhere(
              (c) => c.command != 'back' && c.command != 'save',
            );
            if (index != -1) {
              direct.removeAt(index);
            } else if (!compactBack && direct.any((c) => c.command == 'back')) {
              compactBack = true;
            } else {
              final save = direct.lastIndexWhere((c) => c.command == 'save');
              direct.removeAt(save < 0 ? direct.length - 1 : save);
            }
          }
          final more = commands.where((c) => !direct.contains(c)).toList();

          Widget button(CommandDef c) {
            final isBack = c.command == 'back';
            final action = enabled(c.command) ? () => invoke(c.command) : null;
            final text = labels[c]!;
            final key = ValueKey('$_panelKey-${c.command}');
            final symbol = Icon(
              isBack ? Icons.arrow_back : Icons.check,
              size: icon,
            );
            final compact = isBack && compactBack;
            return UxAction(
              target: path(c),
              text: text,
              onTap: action,
              child: Tooltip(
                message: text.tooltip ?? text.name,
                excludeFromSemantics: true,
                child: SizedBox(
                  width: compact ? target : sizes[c]!.width,
                  child: compact
                      ? IconButton(key: key, onPressed: action, icon: symbol)
                      : TextButton(
                          key: key,
                          onPressed: action,
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.symmetric(
                              horizontal: padding,
                            ),
                            textStyle: style,
                          ),
                          child: Row(
                            children: [
                              symbol,
                              const SizedBox(width: gap),
                              Flexible(
                                child: Text(
                                  text.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            );
          }

          return Row(
            children: [
              for (final c in direct) button(c),
              if (more.isNotEmpty)
                SizedBox(
                  width: target,
                  child: PopupMenuButton<String>(
                    key: ValueKey('$_panelKey-more'),
                    tooltip: resolveSharedMessage(
                      context,
                      'command.more',
                      fallback: 'More commands',
                    ),
                    icon: const Icon(Icons.more_vert),
                    onSelected: invoke,
                    itemBuilder: (context) => [
                      for (final c in more)
                        _CommandItem(
                          key: ValueKey('$_panelKey-${c.command}'),
                          value: c.command,
                          enabled: enabled(c.command),
                          target: path(c),
                          text: labels[c]!,
                        ),
                    ],
                  ),
                ),
              if (hasViewSelector)
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, slot) =>
                        _buildViewSelector(context, slot.maxWidth),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Expose the same action as the visible button on the menu route. Let the
/// menu handle selection and dismissal for both pointer and semantic taps.
class _CommandItem extends PopupMenuItem<String> {
  const _CommandItem({
    super.key,
    required super.value,
    required super.enabled,
    required this.target,
    required this.text,
  }) : super(child: null);

  final UxTargetPath? target;
  final ResolvedText text;

  @override
  PopupMenuItemState<String, _CommandItem> createState() => _CommandItemState();
}

class _CommandItemState extends PopupMenuItemState<String, _CommandItem> {
  @override
  Widget buildChild() => Text(widget.text.name);

  @override
  Widget build(BuildContext context) => UxAction(
    target: widget.target,
    text: widget.text,
    onTap: widget.enabled ? handleTap : null,
    child: super.build(context),
  );
}
