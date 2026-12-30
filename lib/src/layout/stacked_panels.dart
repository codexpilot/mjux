import 'package:flutter/widgets.dart';

/// Marks a vertical split so paged collections can compact their query controls.
class StackedPanelScope extends InheritedWidget {
  const StackedPanelScope({super.key, required super.child});

  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StackedPanelScope>() != null;

  @override
  bool updateShouldNotify(StackedPanelScope oldWidget) => false;
}

/// Both panels stay visible. The layout owns the divider and the row heights.
class StackedPanels extends StatelessWidget {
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
  Widget build(BuildContext context) {
    Widget pane(Widget child, double? height) {
      final content = StackedPanelScope(child: child);
      return height == null
          ? Expanded(child: content)
          : SizedBox(height: height, child: content);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [pane(top, topHeight), ?divider, pane(bottom, bottomHeight)],
    );
  }
}
