import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/message_resolver.dart';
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
  })  : _commands = null,
        _panelKey = null,
        _onCommand = null,
        _isEnabled = null,
        _showBack = false,
        _onBack = null;

  /// Factory for direct command usage (RecordPanel pattern).
  const PanelCommandBar.fromCommands({
    super.key,
    required String this._panelKey,
    required List<CommandDef> this._commands,
    required ValueChanged<String> this._onCommand,
    this._isEnabled,
    this._showBack = false,
    this._onBack,
    this.collectionView,
    this.resolution,
    this.currentPreference,
    this.onViewPreferenceChanged,
  })  : view = null,
        emit = null;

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
    if (availableWidth < 500) {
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
    final commands = _commands!;
    final hasCommands = commands.isNotEmpty || _showBack;
    final hasViewSelector = _shouldShowViewSelector;
    
    if (!hasCommands && !hasViewSelector) return const SizedBox.shrink();
    
    final style = Theme.of(context).textTheme.labelLarge!;
    final labels = {
      for (final c in commands)
        c: resolveName(
          context,
          c.textReference(panelKey: _panelKey!),
        ),
    };
    const target = 48.0, padding = 12.0, icon = 20.0, gap = 6.0;
    final widths = <CommandDef, double>{};
    var labelHeight = 0.0;
    
    final backCommand = CommandDef(command: 'back', textKey: 'command.back', label: 'Back');
    if (_showBack) {
      final backLabel = resolveSharedMessage(context, 'command.back', fallback: 'Back');
      final painter = TextPainter(
        text: TextSpan(text: backLabel, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      widths[backCommand] =
          padding * 2 + icon + gap + painter.width.ceilToDouble();
      if (painter.height > labelHeight) labelHeight = painter.height;
      painter.dispose();
    }
    
    for (final c in commands) {
      final painter = TextPainter(
        text: TextSpan(text: labels[c], style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      widths[c] = padding * 2 + icon + gap + painter.width.ceilToDouble();
      if (painter.height > labelHeight) labelHeight = painter.height;
      painter.dispose();
    }

    void invoke(String command) => _onCommand!(command);
    bool enabled(String command) => _isEnabled?.call(command) ?? true;
    
    return SizedBox(
      height: 48.0,
      child: LayoutBuilder(
        builder: (context, box) {
        var availableForCommands = box.maxWidth;
        const viewSelectorWidth = 200.0;
        if (hasViewSelector) {
          availableForCommands -= viewSelectorWidth;
        }
        
        final allCommands = [
          if (_showBack) backCommand,
          ...commands,
        ];
        final direct = allCommands.toList();
        final more = <CommandDef>[];
        
        bool fits() {
          var width = more.isEmpty ? 0.0 : target;
          for (final c in direct) {
            width += widths[c]! + 8.0;
          }
          return width <= availableForCommands && labelHeight <= box.maxHeight;
        }

        // Simple overflow: move non-primary commands to More menu
        while (!fits() && direct.length > 1) {
          final last = direct.removeLast();
          if (last.command != 'save' && last.command != 'back') {
            more.insert(0, last);
          } else {
            direct.add(last);
            break;
          }
        }
        
        final compact = !fits();
        
        Widget button(CommandDef c) {
          final isBack = c.command == 'back';
          final action = enabled(c.command) 
              ? () => isBack ? _onBack?.call() : invoke(c.command)
              : null;
          final label = isBack 
              ? resolveSharedMessage(context, 'command.back', fallback: 'Back')
              : labels[c]!;
          final symbol = Icon(
            isBack ? Icons.arrow_back : Icons.check, 
            size: icon,
          );
          
          if (compact) {
            return SizedBox(
              width: target,
              child: IconButton(
                key: ValueKey('$_panelKey-${c.command}'),
                tooltip: label,
                onPressed: action,
                icon: symbol,
              ),
            );
          }
          return Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: SizedBox(
              width: widths[c],
              child: TextButton(
                key: ValueKey('$_panelKey-${c.command}'),
                onPressed: action,
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: padding),
                  textStyle: style,
                ),
                child: Row(
                  children: [
                    symbol,
                    const SizedBox(width: gap),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Row(
          children: [
            if (hasCommands) ...[
              for (final c in direct) button(c),
              if (more.isNotEmpty)
                SizedBox(
                  width: target,
                  child: PopupMenuButton<VoidCallback>(
                    key: ValueKey('$_panelKey-more'),
                    tooltip: resolveSharedMessage(
                      context,
                      'command.more',
                      fallback: 'More commands',
                    ),
                    icon: const Icon(Icons.more_horiz),
                    onSelected: (invoke) => invoke(),
                    itemBuilder: (context) => [
                      for (final c in more)
                        PopupMenuItem(
                          key: ValueKey('$_panelKey-${c.command}'),
                          value: () => invoke(c.command),
                          enabled: enabled(c.command),
                          child: Row(
                            children: [
                              const Icon(Icons.check, size: icon),
                              const SizedBox(width: gap),
                              Flexible(child: Text(labels[c]!)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
            if (hasViewSelector) ...[
              if (hasCommands && box.maxWidth >= 480) const Spacer(),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, slot) =>
                      _buildViewSelector(context, slot.maxWidth),
                ),
              ),
            ],
          ],
        );
      },
      ),
    );
  }
}
