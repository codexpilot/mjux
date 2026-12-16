/// Panel scaffold that integrates with native workspace shell.
///
/// Provides AppBar configuration that reserves corner space for
/// universal buttons based on dock placement.
library;

import 'package:material_ui/material_ui.dart';

import '../layout/bar_layout.dart';
import '../workspace/dock_geometry.dart';
import '../workspace/dock_placement.dart';

/// Scaffold for panels that integrates with native workspace shell.
///
/// Provides an AppBar that:
/// - Centers on the same row as universal buttons (50dp toolbar height)
/// - Reserves corner space for floating buttons
/// - Supports panel-specific title and actions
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
    this.titleBarHeight = 50.0,
    this.actions = const [],
    this.leading,
    this.bottom,
    this.floatingActionButton,
    this.backgroundColor,
  });

  /// Panel title displayed in AppBar.
  final String title;

  /// Panel content.
  final Widget body;

  /// Current dock placement (determines corner reservations).
  final DockPlacement dockPlacement;

  /// Height of the title bar in dp.
  ///
  /// Defaults to 50.0 for backward compatibility.
  /// Should match the workspace's configured title bar height.
  final double titleBarHeight;

  /// Actions displayed in AppBar (before corner reservation).
  final List<Widget> actions;

  /// Leading widget (typically Back button for panel history).
  ///
  /// Note: This is different from the universal Navigation button.
  /// It's for panel-level back navigation (e.g., Inspection → Collection).
  final Widget? leading;

  /// Optional widget to display below the AppBar (e.g., tabs).
  final PreferredSizeWidget? bottom;

  /// Optional FAB for panel-specific actions (z-index 500).
  final Widget? floatingActionButton;

  /// Background color for the scaffold.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final geometry = WorkspaceBars.maybeOf(context)?.geometry;
    if (geometry != null) {
      // The outer workspace already reserved the safe insets and keyboard.
      return Padding(
        padding: geometry.panelInsets,
        child: Scaffold(
          primary: false,
          resizeToAvoidBottomInset: false,
          backgroundColor: backgroundColor,
          appBar: AppBar(
            primary: false,
            toolbarHeight: geometry.titleBarHeight,
            automaticallyImplyLeading: false,
            automaticallyImplyActions: false,
            titleSpacing: 0,
            title: _measuredTitle(context, geometry),
            bottom: bottom,
          ),
          body: body,
          floatingActionButton: floatingActionButton,
        ),
      );
    }
    final insets = DockGeometry.headerInsets(dockPlacement);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        toolbarHeight: titleBarHeight,
        automaticallyImplyLeading: false,

        // Reserve leading space for Navigation button (if not covered by rail)
        leadingWidth: leading != null
            ? null // Let Flutter calculate width for explicit leading widget
            : insets.left,
        leading: leading ?? const SizedBox.shrink(),

        // No spacing between leading and title
        titleSpacing: 0,
        title: Text(title, overflow: TextOverflow.ellipsis),

        // Actions with trailing space for Account button (if not covered by rail)
        actions: [
          ...actions,
          SizedBox(width: insets.right),
        ],

        bottom: bottom,
      ),
      body: body,
      floatingActionButton: floatingActionButton,
    );
  }

  Widget _measuredTitle(BuildContext context, DockGeometry geometry) {
    final sections = geometry.titleUsableSections;
    if (sections.isEmpty) return const SizedBox.shrink();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final lanes = rtl ? sections.reversed.toList() : sections;
    final target = geometry.targetExtent;
    double free(Rect lane) =>
        lane.width -
        (lane == lanes.first && leading != null ? target : 0) -
        (lane == lanes.last ? actions.length * target : 0);
    final textLane = lanes.reduce((a, b) => free(a) >= free(b) ? a : b);
    return SizedBox(
      height: geometry.titleBarHeight,
      width: double.infinity,
      child: Stack(
        children: [
          for (final lane in lanes)
            Positioned(
              left: lane.left - geometry.surfaceBounds.left,
              width: lane.width,
              top: 0,
              bottom: 0,
              child: SingleChildScrollView(
                primary: false,
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (lane == lanes.first && leading != null)
                      SizedBox.square(dimension: target, child: leading),
                    if (free(lane) > 0)
                      SizedBox(
                        width: free(lane),
                        child: lane == textLane
                            ? Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: geometry.titleFontSize,
                                ),
                              )
                            : null,
                      ),
                    if (lane == lanes.last)
                      for (final action in actions)
                        SizedBox.square(dimension: target, child: action),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
