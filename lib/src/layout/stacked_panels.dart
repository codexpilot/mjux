import 'package:flutter/widgets.dart';

/// Available only to panels sharing a vertical stack. Expansion is temporary
/// and never changes the column's divider preferences.
class StackedPanelScope extends InheritedWidget {
  const StackedPanelScope({
    super.key,
    required this.expanded,
    required this.toggle,
    required super.child,
  });

  final bool expanded;
  final VoidCallback toggle;

  static StackedPanelScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StackedPanelScope>();

  @override
  bool updateShouldNotify(StackedPanelScope oldWidget) =>
      expanded != oldWidget.expanded;
}

/// Keeps both panels mounted when a collection takes over its column.
class StackedPanels extends StatefulWidget {
  const StackedPanels({
    super.key,
    required this.top,
    required this.bottom,
    this.topHeight,
    this.bottomHeight,
    this.divider,
  });

  final Widget top, bottom;
  final double? topHeight, bottomHeight;
  final Widget? divider;

  @override
  State<StackedPanels> createState() => _StackedPanelsState();
}

enum _Pane { top, bottom }

class _StackedPanelsState extends State<StackedPanels> {
  _Pane? _expanded;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      Widget pane(_Pane side, double? height, Widget child) {
        final expanded = _expanded == side;
        return Visibility(
          visible: _expanded == null || expanded,
          maintainState: true,
          child: SizedBox(
            height: expanded ? box.maxHeight : height ?? box.maxHeight / 2,
            child: StackedPanelScope(
              expanded: expanded,
              toggle: () => setState(() => _expanded = expanded ? null : side),
              child: child,
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pane(_Pane.top, widget.topHeight, widget.top),
          if (widget.divider case final divider?)
            Visibility(visible: _expanded == null, child: divider),
          pane(_Pane.bottom, widget.bottomHeight, widget.bottom),
        ],
      );
    },
  );
}
