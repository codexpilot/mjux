import 'package:jcore/jux.dart' show PanelActionBarConfig;
import 'package:material_ui/material_ui.dart';

import '../layout/bar_layout.dart';
import '../workspace/dock_geometry.dart';
import '../workspace/dock_placement.dart';
import 'action_bar.dart';
import 'panel_frame.dart';

/// Custom panel with the shared title, action placement and corner reservations.
///
/// Usage:
/// ```dart
/// PanelScaffold(
///   dockPlacement: DockPlacement.bottomBar,
///   title: 'ModelX Collection',
///   actions: [
///     IconButton(icon: Icon(Icons.refresh), onPressed: onRefresh),
///     IconButton(icon: Icon(Icons.add), onPressed: onCreate),
///   ],
///   body: collectionListView,
/// )
/// ```
class PanelScaffold extends StatelessWidget {
  const PanelScaffold({
    super.key,
    required this.title,
    required this.body,
    this.dockPlacement = DockPlacement.bottomBar,
    this.actions = const [],
    this.actionBar = const PanelActionBarConfig(),
    this.leading,
    this.bottom,
    this.floatingActionButton,
    this.backgroundColor,
  });

  /// Panel title.
  final String title;

  /// Panel content.
  final Widget body;

  /// Current dock placement (determines corner reservations).
  final DockPlacement dockPlacement;

  /// Icon actions in display order. Supply tooltips for labels and accessibility.
  final List<Widget> actions;

  /// Defaults to an icon row below the panel title.
  final PanelActionBarConfig actionBar;

  /// Leading widget (typically Back button for panel history).
  ///
  /// Note: This is different from the universal Navigation button.
  /// It's for panel-level back navigation (e.g., Inspection → Collection).
  final Widget? leading;

  /// Optional widget to display below the action strip (e.g., tabs).
  final PreferredSizeWidget? bottom;

  /// Optional FAB for panel-specific actions (z-index 500).
  final Widget? floatingActionButton;

  /// Background color for the scaffold.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final geometry = WorkspaceBars.maybeOf(context)?.geometry;
    final font = geometry?.titleFontSize ?? 16.0;
    final style = Theme.of(context).textTheme.titleMedium!
        .copyWith(fontSize: font);
    final frame = PanelFrame(
      bars: (
        title: geometry?.titleBarHeight ?? kPanelBarHeight,
        font: font,
        toolbar: geometry?.toolbarHeight ?? kPanelBarHeight,
      ),
      config: actionBar,
      title: Text(
        title,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      titleSize: PanelFrame.measure(context, title, style),
      titlePadding: const EdgeInsets.symmetric(horizontal: 14),
      corners:
          geometry?.cornerReservations ??
          DockGeometry.headerInsets(dockPlacement),
      leading: leading,
      actionCount: actions.length,
      toolbar: actions.isEmpty
          ? null
          : ActionStrip(
              panel: title,
              showLabels: actionBar.showLabels,
              controls: [
                for (final action in actions)
                  (
                    button: action,
                    label: switch (action) {
                      IconButton(:final tooltip) ||
                      PopupMenuButton(:final tooltip) => tooltip ?? '',
                      Tooltip(:final message) => message ?? '',
                      _ => '',
                    },
                  ),
              ],
            ),
      body: bottom == null
          ? body
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: bottom!.preferredSize.height, child: bottom),
                Expanded(child: body),
              ],
            ),
    );
    return Padding(
      padding: geometry?.panelInsets ?? EdgeInsets.zero,
      child: Scaffold(
        primary: geometry == null,
        resizeToAvoidBottomInset: geometry == null,
        backgroundColor: backgroundColor,
        floatingActionButton: floatingActionButton,
        body: geometry == null ? SafeArea(child: frame) : frame,
      ),
    );
  }
}
