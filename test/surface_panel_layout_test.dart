import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:jcore/data.dart' show Numeric;
import 'package:jcore/jux.dart'
    show SurfaceLayoutDefinition, SurfaceLayoutKind, WorkspaceBar;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Widget host(double width, double height, Widget child) => MaterialApp(
    home: Scaffold(
      body: SizedBox(width: width, height: height, child: child),
    ),
  );

  Map<String, Widget> panels(Iterable<String> keys) => {
    for (final key in keys) key: SizedBox.expand(key: ValueKey('panel-$key')),
  };

  Widget surfaceLayout({
    required SurfaceLayoutKind layout,
    required String surfaceKey,
    required Map<String, Widget> panels,
    String? activeSlot,
    bool majorOnLeading = true,
    Map<String, int> minimumColumns = const {},
    Map<String, String>? columnIdentities,
    Map<String, String>? panelIdentities,
    double initialCenterShare = .5,
    double minimumStackPaneExtent = 160,
    Key? centerDividerKey,
    Map<String, String> panelLabels = const {},
  }) {
    final definition = SurfaceLayoutDefinition.forKind(layout);
    return JuxSurfaceLayout(
      layout: layout,
      surfaceKey: surfaceKey,
      panels: panels,
      activeSlot: activeSlot,
      majorOnLeading: majorOnLeading,
      minimumColumns: minimumColumns,
      columnIdentities:
          columnIdentities ??
          {
            for (final column in definition.columns)
              column.key: 'test.$surfaceKey.column.${column.key}',
          },
      panelIdentities:
          panelIdentities ??
          {
            for (final slot in panels.keys)
              slot: 'test.$surfaceKey.panel.$slot',
          },
      initialCenterShare: initialCenterShare,
      minimumStackPaneExtent: minimumStackPaneExtent,
      centerDividerKey: centerDividerKey,
      panelLabels: panelLabels,
    );
  }

  Finder panel(String key) => find.byKey(ValueKey('panel-$key'));

  testWidgets('single and equal dual arrangements render expected widths', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        800,
        600,
        surfaceLayout(
          layout: SurfaceLayoutKind.single,
          surfaceKey: 'single',
          panels: panels(['primary']),
        ),
      ),
    );
    expect(tester.getSize(panel('primary')).width, 800);
    expect(find.byType(UxResizeHandle), findsNothing);

    await tester.pumpWidget(
      host(
        900,
        600,
        surfaceLayout(
          layout: SurfaceLayoutKind.dualEqual,
          surfaceKey: 'dual-equal',
          panels: panels(['first', 'second']),
        ),
      ),
    );
    expect(tester.getSize(panel('first')).width, 450);
    expect(tester.getSize(panel('second')).width, 450);
    expect(tester.getTopLeft(panel('second')).dx, 450);
  });

  testWidgets('minor remains fixed while major fills surplus in either order', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        900,
        600,
        surfaceLayout(
          layout: SurfaceLayoutKind.dualMajorMinor,
          surfaceKey: 'major-minor',
          panels: panels(['major', 'minor']),
        ),
      ),
    );
    expect(tester.getSize(panel('minor')).width, 320);
    expect(tester.getSize(panel('major')).width, 580);
    expect(tester.widgetList(find.byType(UxResizeHandle)), isEmpty);

    await tester.pumpWidget(
      host(
        1200,
        600,
        surfaceLayout(
          layout: SurfaceLayoutKind.dualMajorMinor,
          surfaceKey: 'major-minor-right',
          majorOnLeading: false,
          panels: panels(['major', 'minor']),
        ),
      ),
    );
    expect(tester.getSize(panel('minor')).width, 320);
    expect(tester.getSize(panel('major')).width, 880);
    expect(tester.getTopLeft(panel('major')).dx, 320);

    await tester.pumpWidget(
      host(
        900,
        600,
        surfaceLayout(
          layout: SurfaceLayoutKind.dualMajorMinor,
          surfaceKey: 'major-minor-custom',
          minimumColumns: const {'minor': 3},
          panels: panels(['major', 'minor']),
        ),
      ),
    );
    expect(tester.getSize(panel('minor')).width, 480);
    expect(tester.getSize(panel('major')).width, 420);
  });

  testWidgets('logical Panel and column identities must be unique', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        1400,
        800,
        surfaceLayout(
          layout: SurfaceLayoutKind.tripleTwoThreeTwo,
          surfaceKey: 'duplicate-identities',
          panels: panels(['left', 'center', 'right']),
          panelIdentities: const {
            'left': 'left-panel',
            'center': 'same-panel',
            'right': 'same-panel',
          },
        ),
      ),
    );
    expect(tester.takeException(), isA<ArgumentError>());

    await tester.pumpWidget(
      host(
        1400,
        800,
        surfaceLayout(
          layout: SurfaceLayoutKind.tripleTwoThreeTwo,
          surfaceKey: 'duplicate-column-identities',
          panels: panels(['left', 'center', 'right']),
          columnIdentities: const {
            'left': 'same-column',
            'centerColumn': 'same-column',
            'right': 'right-column',
          },
        ),
      ),
    );
    expect(tester.takeException(), isA<ArgumentError>());
  });

  testWidgets('narrow width shows the active Panel and retains parked state', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var width = 800.0;
    var layout = SurfaceLayoutKind.dualEqual;
    late StateSetter update;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SizedBox(
                width: width,
                height: 500,
                child: surfaceLayout(
                  layout: layout,
                  surfaceKey: 'responsive-retention',
                  activeSlot: layout == SurfaceLayoutKind.dualEqual
                      ? 'second'
                      : 'major',
                  panelIdentities: layout == SurfaceLayoutKind.dualEqual
                      ? const {'first': 'collection', 'second': 'detail'}
                      : const {'major': 'collection', 'minor': 'detail'},
                  panels: layout == SurfaceLayoutKind.dualEqual
                      ? {
                          'first': const _StatefulPanel(
                            key: ValueKey('stateful-collection'),
                            label: 'collection',
                          ),
                          'second': const _StatefulPanel(
                            key: ValueKey('stateful-detail'),
                            label: 'detail',
                          ),
                        }
                      : {
                          'major': const _StatefulPanel(
                            key: ValueKey('stateful-collection'),
                            label: 'collection',
                          ),
                          'minor': const _StatefulPanel(
                            key: ValueKey('stateful-detail'),
                            label: 'detail',
                          ),
                        },
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('collection:0'));
    await tester.pump();
    expect(find.text('collection:1'), findsOneWidget);

    update(() => width = 500);
    await tester.pump();
    expect(find.text('detail:0'), findsOneWidget);
    expect(find.text('collection:1'), findsNothing);

    update(() {
      width = 800;
      layout = SurfaceLayoutKind.dualMajorMinor;
    });
    await tester.pump();
    expect(find.text('collection:1'), findsOneWidget);
    expect(find.text('detail:0'), findsOneWidget);
    expect(find.byType(UxResizeHandle), findsNothing);
  });

  testWidgets('equal and weighted layouts use their JCore catalog widths', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        1200,
        800,
        surfaceLayout(
          layout: SurfaceLayoutKind.tripleEqual,
          surfaceKey: 'triple-equal',
          panels: panels(['first', 'center', 'last']),
        ),
      ),
    );
    for (final key in ['first', 'center', 'last']) {
      expect(tester.getSize(panel(key)).width, 400, reason: key);
    }

    await tester.pumpWidget(
      host(
        1400,
        800,
        surfaceLayout(
          layout: SurfaceLayoutKind.tripleTwoThreeTwo,
          surfaceKey: 'triple-weighted',
          panels: panels(['left', 'center', 'right']),
        ),
      ),
    );
    for (final (key, width) in [
      ('left', 400.0),
      ('center', 600.0),
      ('right', 400.0),
    ]) {
      expect(tester.getSize(panel(key)).width, width, reason: key);
    }
  });

  testWidgets(
    'four-panel layout shares center width and splits center height',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        host(
          1400,
          1000,
          surfaceLayout(
            layout: SurfaceLayoutKind.fourCenterSubpanel,
            surfaceKey: 'four-layout',
            panels: panels(['left', 'center', 'right', 'subpanel']),
            columnIdentities: const {
              'left': 'query-explorer',
              'centerColumn': 'query-designer-and-tools',
              'right': 'query-inspector',
            },
            panelIdentities: const {
              'left': 'query-explorer',
              'center': 'query-designer',
              'right': 'query-inspector',
              'subpanel': 'query-tools',
            },
            panelLabels: const {'center': 'Center', 'subpanel': 'Subpanel'},
          ),
        ),
      );

      expect(tester.getSize(panel('left')).width, 400);
      expect(tester.getSize(panel('center')).width, 600);
      expect(tester.getSize(panel('subpanel')).width, 600);
      expect(tester.getSize(panel('right')).width, 400);
      expect(tester.getTopLeft(panel('right')).dx, 1000);
      expect(tester.getTopLeft(panel('subpanel')).dy, greaterThan(0));
      expect(find.byType(UxResizeHandle), findsNWidgets(3));
      expect(
        tester
            .widget<UxResizeHandle>(
              find.byKey(
                const ValueKey(
                  'divider-four-layout-fourCenterSubpanel-columns-0',
                ),
              ),
            )
            .target
            .encoded,
        contains('split.query-explorer.query-designer-and-tools'),
      );
      final centerDivider = find.byKey(
        const ValueKey(
          'surface-layout-divider-four-layout-fourCenterSubpanel-stack',
        ),
      );
      expect(centerDivider, findsOneWidget);
      expect(tester.widget<UxResizeHandle>(centerDivider).enabled, isTrue);
      final centerHeight = tester.getSize(panel('center')).height;
      await tester.drag(centerDivider, const Offset(0, 64));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel('center')).height, greaterThan(centerHeight));
      expect(
        tester.getSize(panel('subpanel')).height,
        lessThan(1000 - centerHeight - 28),
      );
      expect(tester.getSize(panel('left')).width, 400);
      expect(tester.getSize(panel('center')).width, 600);
      expect(tester.getSize(panel('subpanel')).width, 600);
      expect(tester.getSize(panel('right')).width, 400);
    },
  );

  testWidgets('short center stack keeps its active Panel reachable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var height = 300.0;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SizedBox(
                width: 1400,
                height: height,
                child: surfaceLayout(
                  layout: SurfaceLayoutKind.fourCenterSubpanel,
                  surfaceKey: 'short-center-stack',
                  activeSlot: 'subpanel',
                  minimumStackPaneExtent: 146,
                  panels: panels(['left', 'center', 'right', 'subpanel']),
                ),
              );
            },
          ),
        ),
      ),
    );
    expect(tester.getSize(panel('subpanel')).height, 300);
    expect(panel('center'), findsNothing);
    expect(find.byType(UxResizeHandle), findsNWidgets(2));

    update(() => height = 500);
    await tester.pump();
    expect(tester.getSize(panel('center')).height, greaterThan(146));
    expect(tester.getSize(panel('subpanel')).height, greaterThan(146));
    expect(find.byType(UxResizeHandle), findsNWidgets(3));
  });

  testWidgets('first divider drag after a short resize uses the shown split', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        1400,
        428,
        surfaceLayout(
          layout: SurfaceLayoutKind.fourCenterSubpanel,
          surfaceKey: 'short-drag',
          initialCenterShare: .8,
          minimumStackPaneExtent: 176,
          panels: panels(['left', 'center', 'right', 'subpanel']),
        ),
      ),
    );
    final divider = find.byKey(
      const ValueKey(
        'surface-layout-divider-short-drag-fourCenterSubpanel-stack',
      ),
    );
    final before = tester.getSize(panel('center')).height;
    expect(before, 224);
    await tester.drag(divider, const Offset(0, -24));
    await tester.pumpAndSettle();
    expect(tester.getSize(panel('center')).height, closeTo(200, .1));
  });

  testWidgets('keyboard adjustment starts from a constrained visible split', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      host(
        1400,
        428,
        surfaceLayout(
          layout: SurfaceLayoutKind.fourCenterSubpanel,
          surfaceKey: 'short-keyboard',
          initialCenterShare: .8,
          minimumStackPaneExtent: 176,
          panels: panels(['left', 'center', 'right', 'subpanel']),
        ),
      ),
    );
    final divider = find.byKey(
      const ValueKey(
        'surface-layout-divider-short-keyboard-fourCenterSubpanel-stack',
      ),
    );
    expect(tester.getSize(panel('center')).height, 224);
    final focusNode = tester
        .widget<Focus>(
          find.descendant(of: divider, matching: find.byType(Focus)),
        )
        .focusNode!;
    focusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(tester.getSize(panel('center')).height, 208);
  });

  testWidgets('column split survives a temporary width fallback', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var width = 1400.0;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SizedBox(
                width: width,
                height: 700,
                child: surfaceLayout(
                  layout: SurfaceLayoutKind.tripleTwoThreeTwo,
                  surfaceKey: 'weight-retention',
                  activeSlot: 'center',
                  panels: panels(['left', 'center', 'right']),
                ),
              );
            },
          ),
        ),
      ),
    );
    final divider = find.byKey(
      const ValueKey('divider-weight-retention-tripleTwoThreeTwo-columns-0'),
    );
    await tester.drag(divider, const Offset(64, 0));
    await tester.pumpAndSettle();
    final resizedWidth = tester.getSize(panel('left')).width;
    expect(resizedWidth, closeTo(464, .1));

    update(() => width = 1000);
    await tester.pumpAndSettle();
    expect(panel('left'), findsNothing);
    update(() => width = 1400);
    await tester.pumpAndSettle();
    expect(tester.getSize(panel('left')).width, closeTo(resizedWidth, .1));
  });

  testWidgets('parked Panel keeps its scroll offset and cannot retain focus', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var width = 1400.0;
    late StateSetter update;
    final scroll = ScrollController();
    final focus = FocusNode();
    final text = TextEditingController();
    addTearDown(scroll.dispose);
    addTearDown(focus.dispose);
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SizedBox(
                width: width,
                height: 700,
                child: surfaceLayout(
                  layout: SurfaceLayoutKind.tripleTwoThreeTwo,
                  surfaceKey: 'retained-scroll-focus',
                  activeSlot: 'center',
                  panels: {
                    'left': SingleChildScrollView(
                      controller: scroll,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: 2000,
                        height: 700,
                        child: TextField(
                          key: const ValueKey('parked-field'),
                          controller: text,
                          focusNode: focus,
                        ),
                      ),
                    ),
                    'center': const SizedBox.expand(
                      key: ValueKey('panel-center'),
                    ),
                    'right': const SizedBox.expand(
                      key: ValueKey('panel-right'),
                    ),
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(200, 350));
    await tester.enterText(find.byKey(const ValueKey('parked-field')), 'draft');
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    scroll.jumpTo(1500);
    await tester.pumpAndSettle();
    expect(scroll.offset, 1500);

    update(() => width = 1000);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    expect(text.text, 'draft');
    expect(scroll.offset, 1500);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    expect(text.text, 'draft');

    update(() => width = 1400);
    await tester.pumpAndSettle();
    expect(text.text, 'draft');
    expect(scroll.offset, 1500);
    await tester.tapAt(const Offset(200, 350));
    await tester.pump();
    expect(focus.hasFocus, isTrue);
  });

  testWidgets('short center stack releases and restores Panel focus', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var height = 1000.0;
    late StateSetter update;
    final focus = FocusNode();
    final text = TextEditingController();
    addTearDown(focus.dispose);
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SizedBox(
                width: 1400,
                height: height,
                child: surfaceLayout(
                  layout: SurfaceLayoutKind.fourCenterSubpanel,
                  surfaceKey: 'vertical-focus-retention',
                  activeSlot: 'subpanel',
                  panels: {
                    'left': const SizedBox.expand(key: ValueKey('panel-left')),
                    'center': TextField(
                      key: const ValueKey('vertical-focused-field'),
                      controller: text,
                      focusNode: focus,
                    ),
                    'right': const SizedBox.expand(
                      key: ValueKey('panel-right'),
                    ),
                    'subpanel': const SizedBox.expand(
                      key: ValueKey('panel-subpanel'),
                    ),
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tapAt(const Offset(700, 250));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    update(() => height = 320);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    expect(text.text, '');

    update(() => height = 1000);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(700, 250));
    await tester.pump();
    expect(focus.hasFocus, isTrue);
  });

  testWidgets('unrelated split preference change does not cancel a drag', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = PanelLayoutPreferences(
      scope: null,
      open: SharedPreferences.getInstance,
    );
    await preferences.ready;
    addTearDown(preferences.dispose);
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspaceBars(
            bar: WorkspaceBar(span: Numeric.from(160)),
            capacity: 8,
            panelPreferences: preferences,
            child: SizedBox(
              width: 1400,
              height: 1000,
              child: surfaceLayout(
                layout: SurfaceLayoutKind.fourCenterSubpanel,
                surfaceKey: 'other-preference',
                panels: panels(['left', 'center', 'right', 'subpanel']),
              ),
            ),
          ),
        ),
      ),
    );
    final divider = find.byKey(
      const ValueKey(
        'surface-layout-divider-other-preference-fourCenterSubpanel-stack',
      ),
    );
    final initial = tester.getSize(panel('center')).height;
    final gesture = await tester.startGesture(
      tester.getCenter(divider),
      kind: PointerDeviceKind.touch,
    );
    await gesture.moveBy(const Offset(0, 48));
    await tester.pump();
    await preferences.setWeights('different-surface', {'other': 2});
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getSize(panel('center')).height, greaterThan(initial));
  });

  testWidgets('external split reset replaces the last drag preview', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = PanelLayoutPreferences(
      scope: null,
      open: SharedPreferences.getInstance,
    );
    await preferences.ready;
    addTearDown(preferences.dispose);
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const dividerKey = ValueKey('external-reset-divider');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkspaceBars(
            bar: WorkspaceBar(span: Numeric.from(160)),
            capacity: 8,
            panelPreferences: preferences,
            child: SizedBox(
              width: 1400,
              height: 1000,
              child: surfaceLayout(
                layout: SurfaceLayoutKind.fourCenterSubpanel,
                surfaceKey: 'external-reset',
                centerDividerKey: dividerKey,
                panels: panels(['left', 'center', 'right', 'subpanel']),
              ),
            ),
          ),
        ),
      ),
    );
    final initial = tester.getSize(panel('center')).height;
    await tester.drag(find.byKey(dividerKey), const Offset(0, 48));
    await tester.pumpAndSettle();
    expect(tester.getSize(panel('center')).height, greaterThan(initial));

    await preferences.resetSurface('external-reset-fourCenterSubpanel-stack');
    await tester.pumpAndSettle();
    expect(tester.getSize(panel('center')).height, closeTo(initial, .01));
  });
}

class _StatefulPanel extends StatefulWidget {
  const _StatefulPanel({super.key, required this.label});

  final String label;

  @override
  State<_StatefulPanel> createState() => _StatefulPanelState();
}

class _StatefulPanelState extends State<_StatefulPanel> {
  var _count = 0;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: () => setState(() => _count++),
      child: Text('${widget.label}:$_count'),
    ),
  );
}
