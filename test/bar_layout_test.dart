import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jcore.dart' as jux;
import 'package:jcore/metax.dart' show IWorkspaceData;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TextOnly implements IWorkspaceData {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('Unexpected data request');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget host(
    double width,
    Widget child, {
    TextDirection direction = TextDirection.ltr,
  }) => MaterialApp(
    home: Scaffold(
      body: Directionality(
        textDirection: direction,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );

  BarItem item(String id, [jux.IBar? bar]) => BarItem(
    bar: bar,
    child: SizedBox(key: ValueKey(id), height: 32, width: 20),
  );
  Finder byId(String id) => find.byKey(ValueKey(id));

  testWidgets(
    'three Panels split 1150 dp and nested fields use only their editor width',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final fixed = jux.Bar(minCol: 2);
      await tester.pumpWidget(
        host(
          1150,
          BarLayout(
            children: [
              item('collection', fixed),
              BarItem(
                bar: jux.Bar(minCol: 2, weight: jux.Numeric('0.5')),
                child: BarLayout(
                  key: const ValueKey('editor'),
                  children: [
                    item('name', jux.Bar(weight: jux.Numeric('0.25'))),
                    item('code', jux.Bar(weight: jux.Numeric('0.75'))),
                  ],
                ),
              ),
              item('related', fixed),
            ],
          ),
        ),
      );
      for (final (key, width) in [
        ('collection', 320.0),
        ('editor', 510.0),
        ('related', 320.0),
        ('name', 207.5),
        ('code', 302.5),
      ]) {
        expect(tester.getSize(byId(key)).width, width, reason: key);
      }
      expect(tester.getTopLeft(byId('related')).dx, 830);
    },
  );

  testWidgets(
    'end anchor follows direction while content stays centered inside its slot',
    (tester) async {
      final anchored = jux.Bar(
        anchor: {jux.BarAnchor.end, jux.BarAnchor.bottom},
        alignment: (
          horizontal: jux.BarAlign.center,
          vertical: jux.BarAlign.start,
        ),
      );
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          host(
            480,
            SizedBox(
              height: 100,
              child: BarLayout(
                children: [item('first', jux.Bar()), item('end', anchored)],
              ),
            ),
            direction: direction,
          ),
        );
        final pos = tester.getTopLeft(byId('end'));
        expect(pos.dx, direction == TextDirection.ltr ? 390 : 70);
        expect(pos.dy, 68);
      }
    },
  );

  testWidgets(
    'opposite anchors span free space and vertical alignment centers a short child',
    (tester) async {
      final bar = jux.Bar(
        anchor: {jux.BarAnchor.start, jux.BarAnchor.end},
        alignment: (
          horizontal: jux.BarAlign.stretch,
          vertical: jux.BarAlign.center,
        ),
      );
      await tester.pumpWidget(
        host(
          460,
          SizedBox(
            height: 100,
            child: BarLayout(children: [item('both', bar)]),
          ),
        ),
      );
      expect(tester.getRect(byId('both')), const Rect.fromLTWH(0, 34, 460, 32));
    },
  );

  testWidgets(
    'a keep row can scroll to the final item while wrap starts a new row',
    (tester) async {
      await tester.pumpWidget(
        host(
          300,
          SingleChildScrollView(
            child: BarLayout(
              children: [
                item('a', jux.Bar()),
                item('b', jux.Bar()),
                item('c', jux.Bar(behaviour: jux.BarBehaviour.wrap)),
              ],
            ),
          ),
        ),
      );
      expect(tester.getTopLeft(byId('b')), const Offset(160, 0));
      expect(tester.getTopLeft(byId('c')), const Offset(0, 32));
      await tester.dragFrom(tester.getCenter(byId('a')), const Offset(-90, 0));
      await tester.pumpAndSettle();
      expect(tester.getTopRight(byId('b')).dx, 300);
    },
  );

  testWidgets(
    'releases lower collapse orders first, keeps state and restores source order',
    (tester) async {
      jux.IBar optional(int order) =>
          jux.Bar(behaviour: jux.BarBehaviour.collapse, collapseOrder: order);
      Widget screen(double width) => host(
        width,
        SingleChildScrollView(
          child: BarLayout(
            children: [
              item('later', optional(2)),
              BarItem(
                bar: optional(0),
                child: const TextField(key: ValueKey('first')),
              ),
              item('required', jux.Bar()),
            ],
          ),
        ),
      );
      await tester.pumpWidget(screen(480));
      await tester.enterText(byId('first'), 'Keep this');
      await tester.pumpWidget(screen(320));
      expect(byId('first'), findsNothing);
      expect(byId('later'), findsOneWidget);
      expect(byId('required'), findsOneWidget);
      await tester.tap(find.text('More details'));
      await tester.pumpAndSettle();
      expect(find.text('Keep this'), findsOneWidget);
      expect(tester.getTopLeft(byId('first')).dy, 32);
      await tester.tap(find.text('Show less'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(screen(480));
      expect(find.text('More details'), findsNothing);
      expect(find.text('Keep this'), findsOneWidget);
      expect(tester.getTopLeft(byId('first')).dx, 160);
    },
  );

  testWidgets(
    'a real Form reflows without losing the editor, draft or selection',
    (tester) async {
      const panel = jux.PanelDef(
        key: 'edit',
        schemaVersion: 1,
        uix: jux.UIX.formPanel,
        title: 'Edit',
        dataSchemaRef: 'modelx',
        commands: [],
        fields: [
          jux.FieldBinding(
            key: 'n',
            label: 'Name',
            control: 'text',
            readOnly: false,
          ),
          jux.FieldBinding(
            key: 'description',
            label: 'Description',
            control: 'text',
            readOnly: false,
          ),
        ],
      );
      final data = _TextOnly();
      final record = <String, dynamic>{};
      Widget screen(double width) => host(
        width,
        FormBody(
          panel: panel,
          record: record,
          client: data,
          channelId: 1,
          onChanged: (key, value) => record[key] = value,
        ),
      );
      await tester.pumpWidget(screen(375));
      final editors = find.byType(EditableText);
      expect(tester.getSize(find.byType(TextFormField).first).width, 187.5);
      await tester.enterText(editors.last, 'Draft');
      final editor = tester.widget<EditableText>(editors.last);
      editor.controller.selection = const TextSelection.collapsed(offset: 2);
      for (final width in [319.0, 320.0, 375.0]) {
        await tester.pumpWidget(screen(width));
        await tester.pumpAndSettle();
        final current = tester.widget<EditableText>(editors.last);
        expect(current.controller, same(editor.controller));
        expect(current.controller.selection.baseOffset, 2);
        expect(current.focusNode.hasFocus, isTrue);
        expect(current.controller.text, 'Draft');
        expect(record['description'], 'Draft');
        expect(
          tester.getTopLeft(editors.last).dy >
              tester.getTopLeft(editors.first).dy,
          width < 320,
        );
      }
    },
  );

  testWidgets(
    'compact caps implicit fields at two and the rail uses the window class',
    (tester) async {
      Widget screen(double width) => host(
        width,
        AdaptiveWorkspaceRenderer(
          accountButton: const SizedBox(),
          onNavigationPressed: () {},
          onGlobalActionsPressed: () {},
          layout: (geometry, size, settings, _, _) => Stack(
            children: [
              Positioned.fromRect(
                rect: geometry.surfaceBounds,
                child: BarLayout(
                  children: [item('one'), item('two'), item('three')],
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(screen(599));
      await tester.pumpAndSettle();
      expect(tester.getSize(byId('one')).width, 299.5);
      expect(tester.getTopLeft(byId('three')).dy, greaterThan(0));
      await tester.pumpWidget(screen(600));
      expect(tester.getSize(byId('one')).width, closeTo(550 / 3, 1e-8));
      expect(tester.getTopLeft(byId('three')).dy, 0);
    },
  );
  testWidgets('a hidden invalid form field can be revealed and corrected', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      host(
        300,
        Form(
          key: form,
          child: SingleChildScrollView(
            child: BarLayout(
              children: [
                item('required', jux.Bar()),
                BarItem(
                  bar: jux.Bar(behaviour: jux.BarBehaviour.collapse),
                  child: TextFormField(
                    validator: (value) => value == 'ok' ? null : 'Required',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byType(TextFormField), findsNothing);
    final errors = form.currentState!.validateGranularly();
    BarLayout.reveal(errors.single.context);
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'ok');
    expect(form.currentState!.validate(), isTrue);
  });

  testWidgets(
    'panel rows and dock reserve 50 dp each, including the corner zones',
    (tester) async {
      for (final width in [375.0, 800.0]) {
        await tester.pumpWidget(
          host(
            width,
            AdaptiveWorkspaceRenderer(
              accountButton: const Icon(Icons.account_circle),
              onNavigationPressed: () {},
              onGlobalActionsPressed: () {},
              layout: (geometry, size, settings, _, _) => Stack(
                children: [
                  Positioned.fromRect(
                    rect: geometry.surfaceBounds,
                    child: BarLayout.active(
                      bar: jux.Bar(minCol: 2),
                      child: Column(
                        children: [
                          PanelTopBar(
                            title: 'Models',
                            cornerOffsets: geometry.cornerReservations,
                          ),
                          const PanelToolbar(commands: []),
                          const Expanded(
                            child: SizedBox.expand(key: ValueKey('body')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(PanelTopBar)).height, 50);
        expect(tester.getSize(find.byType(PanelToolbar)).height, 50);
        expect(tester.getTopLeft(byId('body')).dy, 100);
        expect(tester.getSize(byId('body')).height, width == 375 ? 450 : 500);
        expect(tester.getCenter(find.byIcon(Icons.menu)), const Offset(25, 25));
        expect(
          tester.getCenter(find.byIcon(Icons.account_circle)),
          Offset(width - 25, 25),
        );
        expect(tester.getTopLeft(find.text('Models')).dx, 50);
        expect(tester.getTopRight(find.text('Models')).dx, width - 50);
      }
    },
  );
  testWidgets(
    'a wide Compact viewport keeps extra fixed items reachable by scrolling',
    (tester) async {
      final bar = jux.WorkspaceBar();
      await tester.pumpWidget(
        host(
          599,
          WorkspaceBars(
            bar: bar,
            capacity: bar.capacityFor(599),
            child: BarLayout(
              children: [
                item('one', jux.Bar()),
                item('two', jux.Bar()),
                item('three', jux.Bar()),
              ],
            ),
          ),
        ),
      );
      expect(tester.getTopRight(byId('two')).dx, 599);
      expect(tester.getTopLeft(byId('three')), const Offset(599, 0));
      await tester.dragFrom(const Offset(440, 200), const Offset(-350, 0));
      await tester.pumpAndSettle();
      expect(tester.getTopRight(byId('three')).dx, 599);
    },
  );
}
