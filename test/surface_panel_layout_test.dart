import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:jcore/data.dart' show Numeric;
import 'package:jcore/jux.dart'
    show SurfaceLayoutDefinition, SurfaceLayoutKind, WorkspaceBar;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:mjux/src/layout/stacked_panels.dart';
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
    String? activePanelIdentity,
    ValueChanged<String>? onPanelActivated,
    bool majorOnLeading = true,
    Map<String, int> minimumColumns = const {},
    Map<String, SurfaceColumnWidth> columnWidths = const {},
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
      activePanelIdentity: activePanelIdentity,
      onPanelActivated: onPanelActivated,
      majorOnLeading: majorOnLeading,
      minimumColumns: minimumColumns,
      columnWidths: columnWidths,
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

  for (final kind in [
    SurfaceLayoutKind.tripleTopMajorMinor,
    SurfaceLayoutKind.tripleTopMinorMajor,
    SurfaceLayoutKind.tripleTopEqual,
  ]) {
    testWidgets(
      '$kind spans the lower pair and falls back to its active panel',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final geometry = SurfaceLayoutDefinition.forKind(kind);
        final first = geometry.columns.first.slots.single.key;
        final last = geometry.columns.last.slots.single.key;
        Future<void> show(double width, double height) async {
          await tester.pumpWidget(
            host(
              width,
              height,
              surfaceLayout(
                layout: kind,
                surfaceKey: 'orders',
                panels: panels(geometry.slotKeys),
                activeSlot: last,
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await show(1000, 600);
        final top = tester.getRect(panel('top'));
        final left = tester.getRect(panel(first));
        final right = tester.getRect(panel(last));
        expect(top, const Rect.fromLTWH(0, 0, 1000, 180));
        expect(left.topLeft, top.bottomLeft);
        expect(right.topRight, top.bottomRight);
        expect(left.bottom, 600);
        expect(left.width, switch (kind) {
          SurfaceLayoutKind.tripleTopMajorMinor => 680,
          SurfaceLayoutKind.tripleTopMinorMajor => 320,
          _ => 500,
        });
        await show(1000, 339);
        expect(panel('top'), findsNothing);
        expect(tester.getSize(panel(last)), const Size(1000, 339));
        await show(639, 600);
        expect(panel(first), findsNothing);
        expect(tester.getSize(panel(last)), const Size(639, 600));
        await show(1000, 600);
        expect(tester.getRect(panel(first)), left);
        expect(tester.getRect(panel('top')), top);
      },
    );
  }

  test('a stack compresses by tolerance before using the saved share', () {
    const sizing = SurfaceStackSizing(
      top: SurfacePanelHeight(minimum: 280, tolerance: 48),
      bottom: SurfacePanelHeight(minimum: 220, tolerance: 16),
    );
    expect(sizing.minimumHeight, 464);
    expect(sizing.bounds(436), (low: 232.0, high: 232.0));
    expect(sizing.bounds(468), (low: 256.0, high: 256.0));
    expect(sizing.bounds(600), (low: 280.0, high: 380.0));
    const locked = SurfaceStackSizing(
      top: SurfacePanelHeight(minimum: 280, tolerance: 48),
      bottom: SurfacePanelHeight(minimum: 220, locked: true),
    );
    expect(locked.adjustable, isFalse);
    expect(locked.minimumHeight, 452);
    expect(locked.bounds(600), (low: 380.0, high: 380.0));
    const disabled = SurfaceStackSizing(
      top: SurfacePanelHeight(minimum: 280),
      bottom: SurfacePanelHeight(minimum: 220),
      allowResize: false,
    );
    expect(disabled.adjustable, isFalse);
    expect(disabled.minimumHeight, 500);
    expect(disabled.bounds(600), (low: 280.0, high: 380.0));
  });

  testWidgets('both major/minor orders require five Bars', (tester) async {
    for (final leading in [true, false]) {
      for (final width in [720.0, 799.0, 800.0]) {
        await tester.pumpWidget(
          host(
            width,
            600,
            surfaceLayout(
              layout: SurfaceLayoutKind.dualMajorMinor,
              surfaceKey: 'major-minor',
              majorOnLeading: leading,
              panels: panels(['major', 'minor']),
              activeSlot: 'minor',
            ),
          ),
        );
        if (width < 800) {
          expect(panel('major'), findsNothing);
          expect(tester.getSize(panel('minor')).width, width);
        } else {
          expect(tester.getSize(panel('major')).width, 480);
          expect(tester.getSize(panel('minor')).width, 320);
        }
      }
    }
  });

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

  testWidgets('the focused editor survives adding and removing an outline', (
    tester,
  ) async {
    Future<void> show({required bool single}) async {
      final slot = single ? 'primary' : 'second';
      await tester.pumpWidget(
        host(
          800,
          500,
          surfaceLayout(
            layout: single
                ? SurfaceLayoutKind.single
                : SurfaceLayoutKind.dualEqual,
            surfaceKey: 'editor',
            panels: {
              if (!single) 'first': const SizedBox.expand(),
              slot: const TextField(),
            },
            panelIdentities: {if (!single) 'first': 'list', slot: 'form'},
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(single: false);
    final editor = find.byType(EditableText);
    await tester.enterText(editor, 'unsaved');
    final state = tester.state<EditableTextState>(editor);
    for (final single in [true, false]) {
      await show(single: single);
      expect(tester.state(editor), same(state));
      expect(state.widget.focusNode.hasFocus, isTrue);
      expect(state.widget.controller.text, 'unsaved');
    }
  });

  testWidgets('focused Panel stays active and wins compact fallback', (
    tester,
  ) async {
    final secondFocus = FocusNode();
    addTearDown(secondFocus.dispose);
    const fieldKey = ValueKey('active-panel-field');
    var width = 900.0;
    var active = 'first';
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
                  layout: SurfaceLayoutKind.dualEqual,
                  surfaceKey: 'active-fallback',
                  activeSlot: active == 'second' ? 'second' : 'first',
                  activePanelIdentity: active,
                  onPanelActivated: (identity) =>
                      setState(() => active = identity),
                  panelIdentities: const {'first': 'first', 'second': 'second'},
                  panels: {
                    'first': const SizedBox.expand(
                      key: ValueKey('panel-first'),
                    ),
                    'second': TextField(key: fieldKey, focusNode: secondFocus),
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(fieldKey));
    await tester.pumpAndSettle();
    expect(active, 'second');
    expect(secondFocus.hasFocus, isTrue);

    update(() => width = 300);
    await tester.pumpAndSettle();
    expect(find.byKey(fieldKey), findsOneWidget);
    expect(find.byKey(const ValueKey('panel-first')), findsNothing);
    expect(secondFocus.hasFocus, isTrue);

    update(() => width = 900);
    await tester.pumpAndSettle();
    expect(find.byKey(fieldKey), findsOneWidget);
    expect(secondFocus.hasFocus, isTrue);
    expect(active, 'second');
  });

  testWidgets('every multi-Panel layout has a two dp shared boundary', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final definition in SurfaceLayoutDefinition.standard) {
      await tester.pumpWidget(
        host(
          1800,
          1000,
          surfaceLayout(
            layout: definition.kind,
            surfaceKey: definition.kind.name,
            panels: panels(definition.slotKeys),
          ),
        ),
      );
      for (final slot in definition.slotKeys) {
        final outline = find.byKey(
          ValueKey(
            'surface-layout-panel-outline-test.${definition.kind.name}.panel.$slot',
          ),
        );
        if (definition.kind == SurfaceLayoutKind.single) {
          expect(outline, findsNothing);
          continue;
        }
        expect(outline, findsOneWidget, reason: definition.kind.name);
        final decoration = tester.widget<DecoratedBox>(outline).decoration;
        expect(decoration, isA<BoxDecoration>(), reason: slot);
        final border = (decoration as BoxDecoration).border! as Border;
        expect(border.left.width, 1, reason: '$slot left');
        expect(border.right.width, 1, reason: '$slot right');
        expect(border.top.width, 1, reason: '$slot top');
        expect(border.bottom.width, 1, reason: '$slot bottom');
      }
    }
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
        1000,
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
    expect(tester.getSize(panel('major')).width, 520);
  });

  for (final column in [false, true]) {
    for (final duplicate in [false, true]) {
      final kind = column ? 'column' : 'Panel';
      final argument = column ? 'columnIdentities' : 'panelIdentities';
      final problem = duplicate ? 'duplicate' : 'missing';
      testWidgets('rejects $problem $kind identity for the correct reason', (
        tester,
      ) async {
        final identities = {
          'left': 'same',
          if (duplicate) 'center': 'same',
          'right': 'right',
        };
        await tester.pumpWidget(
          host(
            800,
            600,
            surfaceLayout(
              layout: SurfaceLayoutKind.tripleTwoThreeTwo,
              surfaceKey: 'invalid-identities',
              panels: panels(['left', 'center', 'right']),
              columnIdentities: column ? identities : null,
              panelIdentities: column ? null : identities,
            ),
          ),
        );
        expect(
          tester.takeException(),
          isA<ArgumentError>()
              .having((e) => e.name, 'argument', argument)
              .having(
                (e) => e.invalidValue,
                'value',
                duplicate ? 'same' : 'center',
              )
              .having(
                (e) => e.message,
                'reason',
                duplicate
                    ? 'Logical $kind identities must be unique.'
                    : 'Missing logical $kind identity',
              ),
        );
      });
    }
  }

  testWidgets('Tab and Shift+Tab cross Panel edges and skip parked controls', (
    tester,
  ) async {
    final first = FocusNode();
    final second = FocusNode();
    final outside = FocusNode();
    for (final node in [first, second, outside]) {
      addTearDown(node.dispose);
    }
    final width = ValueNotifier(800.0);
    addTearDown(width.dispose);
    await tester.pumpWidget(
      host(
        800,
        600,
        Column(
          children: [
            Focus(
              focusNode: outside,
              child: const SizedBox(height: 40, width: 80),
            ),
            ValueListenableBuilder<double>(
              valueListenable: width,
              builder: (_, value, child) =>
                  SizedBox(width: value, height: 500, child: child),
              child: surfaceLayout(
                layout: SurfaceLayoutKind.dualEqual,
                surfaceKey: 'keyboard',
                activeSlot: 'first',
                panels: {
                  'first': Focus(
                    focusNode: first,
                    child: const SizedBox.expand(),
                  ),
                  'second': Focus(
                    focusNode: second,
                    child: const SizedBox.expand(),
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    );

    Future<Set<FocusNode?>> traverse({required bool reverse}) async {
      first.requestFocus();
      await tester.pump();
      expect(first.hasPrimaryFocus, isTrue);
      final visited = <FocusNode?>{};
      if (reverse) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      for (var i = 0; i < 10; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        visited.add(FocusManager.instance.primaryFocus);
        if (first.hasPrimaryFocus) break;
      }
      if (reverse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      return visited;
    }

    for (final extent in [800.0, 500.0, 800.0]) {
      width.value = extent;
      await tester.pumpAndSettle();
      for (final reverse in [false, true]) {
        final visited = await traverse(reverse: reverse);
        expect(visited, containsAll([first, outside]));
        if (extent == 500) {
          expect(visited, isNot(contains(second)));
          expect(second.canRequestFocus, isFalse);
          expect(find.byType(UxResizeHandle), findsNothing);
        } else {
          final divider = tester
              .widget<Focus>(
                find.descendant(
                  of: find.byType(UxResizeHandle),
                  matching: find.byType(Focus),
                ),
              )
              .focusNode!;
          expect(visited, containsAll([second, divider]));
        }
      }
    }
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

    for (final (layout, major) in const [
      (SurfaceLayoutKind.tripleThreeTwoTwo, 'left'),
      (SurfaceLayoutKind.tripleTwoThreeTwo, 'center'),
      (SurfaceLayoutKind.tripleTwoTwoThree, 'right'),
    ]) {
      const slots = ['left', 'center', 'right'];
      await tester.pumpWidget(
        host(
          1400,
          800,
          surfaceLayout(
            layout: layout,
            surfaceKey: 'triple-weighted',
            panels: panels(slots),
          ),
        ),
      );
      for (final key in slots) {
        expect(
          tester.getSize(panel(key)).width,
          key == major ? 600 : 400,
          reason: '$layout $key',
        );
      }
    }
  });

  testWidgets(
    'a column lock overrides saved splits and leaves the other pair adjustable',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> show({required bool locked}) => tester.pumpWidget(
        host(
          1400,
          800,
          surfaceLayout(
            layout: SurfaceLayoutKind.tripleTwoThreeTwo,
            surfaceKey: 'locks',
            panels: panels(['left', 'center', 'right']),
            columnWidths: {
              'left': SurfaceColumnWidth(minimumBars: 2, locked: locked),
            },
          ),
        ),
      );
      double width(String key) => tester.getSize(panel(key)).width;
      await show(locked: false);
      await tester.drag(find.byType(UxResizeHandle).first, const Offset(48, 0));
      await tester.pumpAndSettle();
      final adjusted = width('left');
      expect(adjusted, greaterThan(400));
      await show(locked: true);
      expect(width('left'), 320);
      expect(find.byType(UxResizeHandle), findsOneWidget);
      final center = width('center');
      await tester.drag(find.byType(UxResizeHandle), const Offset(32, 0));
      await tester.pumpAndSettle();
      expect(width('center'), greaterThan(center));
      expect(width('left'), 320);
      await show(locked: false);
      expect(width('left'), closeTo(adjusted, .01));
    },
  );

  testWidgets(
    'only variable columns compress in proportion to allowed tolerance',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1700, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> show(double width) => tester.pumpWidget(
        host(
          width,
          800,
          surfaceLayout(
            layout: SurfaceLayoutKind.tripleTwoThreeTwo,
            surfaceKey: 'tolerance',
            panels: panels(['left', 'center', 'right']),
            columnWidths: const {
              'left': SurfaceColumnWidth(minimumBars: 3, toleranceBars: 1),
              'center': SurfaceColumnWidth(minimumBars: 5, toleranceBars: 2),
              'right': SurfaceColumnWidth(minimumBars: 2, locked: true),
            },
          ),
        ),
      );
      for (final (width, left, center) in [
        (1600.0, 480.0, 800.0),
        (1360.0, 400.0, 640.0),
        (1120.0, 320.0, 480.0),
        (1700.0, 520.0, 860.0),
      ]) {
        await show(width);
        expect(tester.getSize(panel('left')).width, left);
        expect(tester.getSize(panel('center')).width, center);
        expect(tester.getSize(panel('right')).width, 320);
      }
      await show(1119.9);
      expect(panel('center'), findsNothing);
      expect(panel('right'), findsNothing);
      await show(1360);
      expect(tester.getSize(panel('center')).width, 640);
    },
  );

  testWidgets('tolerance cannot lower the largest minimum of stacked slots', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> show(double width) => tester.pumpWidget(
      host(
        width,
        800,
        surfaceLayout(
          layout: SurfaceLayoutKind.tripleThreeTwoStack,
          surfaceKey: 'stack-floor',
          panels: panels(['left', 'rightTop', 'rightBottom']),
          minimumColumns: const {'rightBottom': 4},
          columnWidths: const {
            'right': SurfaceColumnWidth(minimumBars: 5, toleranceBars: 3),
          },
        ),
      ),
    );
    await show(1119);
    expect(panel('rightTop'), findsNothing);
    await show(1120);
    expect(tester.getSize(panel('rightTop')).width, 640);
    expect(tester.getSize(panel('rightBottom')).width, 640);
  });

  testWidgets('mirrored triples keep the full panel width and equal rows', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (layout, full, fullShare) in [
      (SurfaceLayoutKind.tripleThreeTwoStack, 'left', 3),
      (SurfaceLayoutKind.tripleTwoThreeStack, 'left', 2),
      (SurfaceLayoutKind.tripleStackTwoThree, 'right', 3),
      (SurfaceLayoutKind.tripleStackThreeTwo, 'right', 2),
    ]) {
      final stack = full == 'left' ? 'right' : 'left';
      final top = '${stack}Top';
      final bottom = '${stack}Bottom';
      for (final width in [800.0, 1180.0]) {
        await tester.pumpWidget(
          host(
            width,
            731,
            surfaceLayout(
              layout: layout,
              surfaceKey: 'compare',
              panels: panels([full, top, bottom]),
            ),
          ),
        );
        expect(find.byType(StackedPanelScope), findsNWidgets(2));
        expect(
          find.ancestor(
            of: panel(full),
            matching: find.byType(StackedPanelScope),
          ),
          findsNothing,
        );
        final fullWidth = width * fullShare / 5;
        final stackWidth = width - fullWidth;
        final x = stack == 'left' ? 0.0 : fullWidth;
        expect(
          tester.getRect(panel(full)),
          Rect.fromLTWH(full == 'left' ? 0 : stackWidth, 0, fullWidth, 731),
        );
        expect(
          tester.getRect(panel(top)),
          Rect.fromLTWH(x, 0, stackWidth, 365.5),
        );
        expect(
          tester.getRect(panel(bottom)),
          Rect.fromLTWH(x, 365.5, stackWidth, 365.5),
        );
      }
    }
  });

  testWidgets(
    'equal grid respects the widest minimum and short height fallback',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const slots = ['leftTop', 'leftBottom', 'rightTop', 'rightBottom'];
      Future<void> show(double width, double height, {int min = 2}) =>
          tester.pumpWidget(
            host(
              width,
              height,
              surfaceLayout(
                layout: SurfaceLayoutKind.fourEqualGrid,
                surfaceKey: 'grid',
                activeSlot: 'rightBottom',
                minimumColumns: {'leftTop': min},
                panels: panels(slots),
              ),
            ),
          );
      await show(640, 320);
      expect(find.byType(StackedPanelScope), findsNWidgets(4));
      for (final slot in slots) {
        expect(tester.getSize(panel(slot)), const Size(320, 160));
      }
      await show(959, 600, min: 3);
      expect(tester.getSize(panel('rightBottom')), const Size(959, 600));
      expect(panel('leftTop'), findsNothing);
      await show(1100, 319);
      expect(find.byType(StackedPanelScope), findsNothing);
      expect(tester.getSize(panel('rightBottom')), const Size(1100, 319));
      await show(1100, 720, min: 3);
      expect(find.byType(UxResizeHandle), findsNothing);
      for (final slot in slots) {
        expect(tester.getSize(panel(slot)), const Size(550, 360));
      }
    },
  );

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
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(tester.getSize(panel('center')).height, 224);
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

  testWidgets('both splits survive width fallback and reset independently', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final width = ValueNotifier(1400.0);
    addTearDown(width.dispose);
    const stackKey = ValueKey('retained-center-split');
    await tester.pumpWidget(
      host(
        1400,
        800,
        Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder<double>(
            valueListenable: width,
            builder: (_, value, child) =>
                SizedBox(width: value, height: 728, child: child),
            child: surfaceLayout(
              layout: SurfaceLayoutKind.fourCenterSubpanel,
              surfaceKey: 'both-axes',
              activeSlot: 'center',
              initialCenterShare: .62,
              centerDividerKey: stackKey,
              panels: panels(['left', 'center', 'right', 'subpanel']),
            ),
          ),
        ),
      ),
    );
    final columns = find.byKey(
      const ValueKey('divider-both-axes-fourCenterSubpanel-columns-0'),
    );
    final stack = find.byKey(stackKey);
    await tester.drag(columns, const Offset(48, 0));
    await tester.pumpAndSettle();
    await tester.drag(stack, const Offset(0, -52));
    await tester.pumpAndSettle();

    Future<void> narrowAndRestore(double expectedHeight) async {
      width.value = 1000;
      await tester.pumpAndSettle();
      expect(stack, findsNothing);
      expect(tester.getSize(panel('center')), const Size(1000, 728));
      width.value = 1400;
      await tester.pumpAndSettle();
      expect(tester.getSize(panel('left')).width, closeTo(448, .01));
      expect(
        tester.getSize(panel('center')).height,
        closeTo(expectedHeight, .01),
      );
      expect(
        tester.getSize(panel('subpanel')).height,
        closeTo(700 - expectedHeight, .01),
      );
    }

    await narrowAndRestore(382);
    await tester.tap(stack);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    await narrowAndRestore(434);
  });

  for (final vertical in [false, true]) {
    final axis = vertical ? Axis.vertical : Axis.horizontal;
    testWidgets('constraints alone preserve $axis viewport, scroll and draft', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final size = ValueNotifier(const Size(1400, 428));
      final scroll = ScrollController();
      final focus = FocusNode();
      final text = TextEditingController();
      addTearDown(size.dispose);
      addTearDown(scroll.dispose);
      addTearDown(focus.dispose);
      addTearDown(text.dispose);
      const field = ValueKey('parked-field');
      final editor = SingleChildScrollView(
        controller: scroll,
        scrollDirection: axis,
        child: SizedBox(
          width: vertical ? 600 : 2000,
          height: vertical ? 2000 : 428,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: TextField(key: field, controller: text, focusNode: focus),
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        host(
          1400,
          800,
          Align(
            alignment: Alignment.topLeft,
            child: ValueListenableBuilder<Size>(
              valueListenable: size,
              builder: (_, bounds, child) =>
                  SizedBox.fromSize(size: bounds, child: child),
              // Keep exactly the same widget instance during both resizes.
              child: surfaceLayout(
                layout: SurfaceLayoutKind.fourCenterSubpanel,
                surfaceKey: 'retained-scroll-focus',
                activeSlot: 'subpanel',
                panels: {
                  ...panels(['left', 'center', 'right', 'subpanel']),
                  if (vertical) 'center': editor else 'left': editor,
                },
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byKey(field), 'draft');
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      final viewport = vertical ? 200.0 : 400.0;
      final offset = vertical ? 1780.0 : 1500.0;
      scroll.jumpTo(offset);
      await tester.pumpAndSettle();
      expect(scroll.position.viewportDimension, viewport);
      expect(scroll.offset, offset);

      size.value = vertical ? const Size(1400, 320) : const Size(1000, 428);
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsNothing);
      expect(find.byKey(field, skipOffstage: false), findsOneWidget);
      expect(focus.hasFocus, isFalse);
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      expect(scroll.position.viewportDimension, viewport);
      expect(scroll.offset, offset);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
      expect(text.text, 'draft');

      size.value = const Size(1400, 428);
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsOneWidget);
      expect(text.text, 'draft');
      expect(scroll.position.viewportDimension, viewport);
      expect(scroll.offset, offset);
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(field));
      await tester.pump();
      expect(focus.hasFocus, isTrue);
    });
  }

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

  for (final saved in [true, false]) {
    testWidgets('center split waits for preferences (saved: $saved)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final storage = await SharedPreferences.getInstance();
      const scope = (appKey: 'lab', userKey: 'editor', workspaceKey: 'split');
      const key = 'deferred-fourCenterSubpanel-stack';
      const weights = {'center': .65, 'subpanel': .35};
      if (saved) {
        final seed = PanelLayoutPreferences(
          scope: scope,
          open: () async => storage,
        );
        await seed.setWeights(key, weights);
        seed.dispose();
      }
      final pending = Completer<SharedPreferences>();
      final preferences = PanelLayoutPreferences(
        scope: scope,
        open: () => pending.future,
      );
      addTearDown(preferences.dispose);
      const dividerKey = ValueKey('deferred-divider');
      final divider = find.byKey(dividerKey);
      await tester.pumpWidget(
        host(
          1400,
          728,
          WorkspaceBars(
            bar: WorkspaceBar(span: Numeric.from(160)),
            capacity: 8,
            panelPreferences: preferences,
            child: surfaceLayout(
              layout: SurfaceLayoutKind.fourCenterSubpanel,
              surfaceKey: 'deferred',
              centerDividerKey: dividerKey,
              panels: panels(['left', 'center', 'right', 'subpanel']),
            ),
          ),
        ),
      );
      expect(preferences.isReady, isFalse);
      final loading = tester.widget<UxResizeHandle>(divider);
      expect(loading.enabled, isFalse);
      expect(loading.canReset, isFalse);
      expect(tester.getSize(panel('center')).height, 350);
      await tester.drag(divider, const Offset(0, 48));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel('center')).height, 350);

      pending.complete(storage);
      await preferences.ready;
      await tester.pumpAndSettle();
      expect(preferences.weightsFor(key), saved ? weights : null);
      final ready = tester.widget<UxResizeHandle>(divider);
      expect(ready.enabled, isTrue);
      expect(ready.canReset, isTrue);
      final restored = saved ? 455.0 : 350.0;
      expect(tester.getSize(panel('center')).height, closeTo(restored, .01));
      await tester.drag(divider, const Offset(0, 48));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(panel('center')).height,
        closeTo(restored + 48, .01),
      );
      expect(
        preferences.weightsFor(key)!['center'],
        closeTo((restored + 48) / 700, .001),
      );
    });
  }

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
