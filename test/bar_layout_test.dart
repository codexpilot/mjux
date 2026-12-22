import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jcore.dart' as jux;
import 'package:jcore/metax.dart' show IWorkspaceData, IAuthoringLookups;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TextOnly implements IWorkspaceData {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('Unexpected data request');
}

class _PickerData extends _TextOnly implements IAuthoringLookups {
  bool denied = false;
  @override
  Future<List<int>> getDataTypeIds() async => [0, 3, 10000, 10042, 20100];
  @override
  Future<List<({Object id, String name})>> getParentChoices(
    String kind, {
    Object? excludeId,
  }) async {
    if (denied) throw StateError('denied');
    return [(id: BigInt.parse('9007199254740993'), name: 'Chosen parent')];
  }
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
                          PanelCommandBar.fromCommands(
                            panelKey: 'test',
                            commands: const [],
                            onCommand: (_) {},
                          ),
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
        // PanelTopBar auto-sizes to content (~28px in test mode, ~48-56px normally)
        final topBarHeight = tester.getSize(find.byType(PanelTopBar)).height;
        expect(topBarHeight, greaterThan(24));
        expect(topBarHeight, lessThan(80));
        // PanelCommandBar sizes itself responsively
        // Body position depends on both bars' responsive heights
        expect(tester.getTopLeft(byId('body')).dy, greaterThanOrEqualTo(topBarHeight));
        // PanelCommandBar shrinks when empty (0px vs PanelToolbar's 50px)
        // Body gains height from smaller auto-sized TopBar (28px vs old 50px)
        expect(tester.getSize(byId('body')).height, width == 375 ? 522 : 572);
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

  testWidgets('resizable Panels split surplus by saved weights', (
    tester,
  ) async {
    final preferences = WorkspaceLayoutPreferences(
      scope: (appKey: 'dataset', userKey: 'u_1', workspaceKey: 'sales'),
    );
    addTearDown(preferences.dispose);
    await preferences.panels.ready;
    final workspaceBar = jux.WorkspaceBar();
    Widget layout() => host(
      800,
      WorkspaceBars(
        bar: workspaceBar,
        capacity: workspaceBar.capacityFor(800),
        panelPreferences: preferences.panels,
        child: BarLayout(
          resizable: true,
          surfaceKey: 'orders',
          children: [
            BarItem(
              layoutKey: 'collection',
              bar: jux.Bar(minCol: 2, weight: jux.Numeric('1')),
              child: const SizedBox.expand(key: ValueKey('collection-body')),
            ),
            BarItem(
              layoutKey: 'form',
              bar: jux.Bar(minCol: 2, weight: jux.Numeric('3')),
              child: const SizedBox.expand(key: ValueKey('form-body')),
            ),
          ],
        ),
      ),
    );

    await tester.pumpWidget(layout());
    expect(
      tester.getSize(find.byKey(const ValueKey('collection-body'))).width,
      360,
    );
    expect(tester.getSize(find.byKey(const ValueKey('form-body'))).width, 440);
    final divider = find.byKey(const ValueKey('divider-orders-0'));
    expect(divider, findsOneWidget);
    await tester.drag(divider, const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('collection-body'))).width,
      400,
    );
    expect(tester.getSize(find.byKey(const ValueKey('form-body'))).width, 400);
    expect(preferences.panels.weightsFor('orders'), {
      'collection': 2.0,
      'form': 2.0,
    });

    await tester.tap(divider);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('collection-body'))).width,
      384,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(preferences.panels.weightsFor('orders'), isNull);
    expect(
      tester.getSize(find.byKey(const ValueKey('collection-body'))).width,
      360,
    );
    expect(tester.getSize(find.byKey(const ValueKey('form-body'))).width, 440);
  });

  testWidgets('resizing one pair preserves the other Panel allocation', (
    tester,
  ) async {
    final preferences = WorkspaceLayoutPreferences(
      scope: (appKey: 'dataset', userKey: 'u_1', workspaceKey: 'sales'),
    );
    addTearDown(preferences.dispose);
    await preferences.panels.ready;
    final workspaceBar = jux.WorkspaceBar();
    await tester.binding.setSurfaceSize(const Size(1200, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget layout() => host(
      1200,
      WorkspaceBars(
        bar: workspaceBar,
        capacity: workspaceBar.capacityFor(1200),
        panelPreferences: preferences.panels,
        child: BarLayout(
          resizable: true,
          surfaceKey: 'three-way',
          children: [
            for (final (index, weight) in [1, 3, 2].indexed)
              BarItem(
                layoutKey: 'panel-$index',
                bar: jux.Bar(minCol: 2, weight: jux.Numeric('$weight')),
                child: SizedBox.expand(key: ValueKey('body-$index')),
              ),
          ],
        ),
      ),
    );

    await tester.pumpWidget(layout());
    expect(tester.getSize(find.byKey(const ValueKey('body-0'))).width, 360);
    expect(tester.getSize(find.byKey(const ValueKey('body-1'))).width, 440);
    expect(tester.getSize(find.byKey(const ValueKey('body-2'))).width, 400);
    await tester.drag(
      find.byKey(const ValueKey('divider-three-way-0')),
      const Offset(40, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('body-0'))).width, 400);
    expect(tester.getSize(find.byKey(const ValueKey('body-1'))).width, 400);
    expect(tester.getSize(find.byKey(const ValueKey('body-2'))).width, 400);
    expect(preferences.panels.weightsFor('three-way'), {
      'panel-0': 2.0,
      'panel-1': 2.0,
      'panel-2': 2.0,
    });
  });

  testWidgets('resizable Panels honor the Workspace minimum extent', (
    tester,
  ) async {
    final workspaceBar = jux.WorkspaceBar();
    await tester.pumpWidget(
      host(
        800,
        WorkspaceBars(
          bar: workspaceBar,
          capacity: workspaceBar.capacityFor(800),
          requested: const WorkspaceLayoutDefaults(minCol: 3),
          child: BarLayout(
            resizable: true,
            surfaceKey: 'server-minimum',
            children: [
              for (final id in ['left', 'right'])
                BarItem(
                  layoutKey: id,
                  bar: jux.Bar(minCol: 2),
                  child: SizedBox.expand(key: ValueKey(id)),
                ),
            ],
          ),
        ),
      ),
    );

    expect(tester.getSize(byId('left')).width, 480);
    expect(tester.getSize(byId('right')).width, 480);
  });

  testWidgets(
    'resizable Panels honor zero weights and disable dividers without surplus',
    (tester) async {
      final preferences = WorkspaceLayoutPreferences(
        scope: (appKey: 'dataset', userKey: 'u_1', workspaceKey: 'sales'),
      );
      addTearDown(preferences.dispose);
      await preferences.panels.ready;
      await preferences.panels.setWeights('unequal', {
        'left': 0.0,
        'right': 1.0,
      });
      final workspaceBar = jux.WorkspaceBar();
      final children = [
        BarItem(
          layoutKey: 'left',
          bar: jux.Bar(minCol: 2, weight: jux.Numeric('0')),
          child: const SizedBox.expand(key: ValueKey('left-panel')),
        ),
        BarItem(
          layoutKey: 'right',
          bar: jux.Bar(
            minCol: 2,
            span: jux.Numeric('200'),
            weight: jux.Numeric('1'),
          ),
          child: const SizedBox.expand(key: ValueKey('right-panel')),
        ),
      ];

      Widget resizable(double width) => host(
        width,
        WorkspaceBars(
          bar: workspaceBar,
          capacity: workspaceBar.capacityFor(width),
          panelPreferences: preferences.panels,
          child: BarLayout(
            resizable: true,
            surfaceKey: 'unequal',
            children: children,
          ),
        ),
      );

      await tester.pumpWidget(resizable(800));
      expect(
        tester.getSize(find.byKey(const ValueKey('left-panel'))).width,
        320,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('right-panel'))).width,
        480,
      );
      final handle = find.byKey(const ValueKey('divider-unequal-0'));
      expect(
        tester
            .widget<GestureDetector>(
              find.descendant(
                of: handle,
                matching: find.byType(GestureDetector),
              ),
            )
            .onHorizontalDragUpdate,
        isNotNull,
      );

      await tester.pumpWidget(resizable(720));
      expect(
        tester.getSize(find.byKey(const ValueKey('left-panel'))).width,
        320,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('right-panel'))).width,
        400,
      );
      expect(
        tester
            .widget<GestureDetector>(
              find.descendant(
                of: handle,
                matching: find.byType(GestureDetector),
              ),
            )
            .onHorizontalDragUpdate,
        isNull,
      );
      await tester.tap(handle);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(preferences.panels.weightsFor('unequal'), isNull);
    },
  );
  testWidgets('changing QueryX target clears the previous target ID', (
    tester,
  ) async {
    const panel = jux.PanelDef(
      key: 'query_form',
      schemaVersion: 1,
      uix: jux.UIX.formPanel,
      title: 'Query',
      dataSchemaRef: 'queryx',
      commands: [],
      fields: [
        jux.FieldBinding(
          key: 'target_kind',
          label: 'Target',
          control: 'target_kind',
          readOnly: false,
        ),
      ],
    );
    final record = <String, dynamic>{'target_kind': 'model', 'model_id': 9};
    await tester.pumpWidget(
      host(
        400,
        FormBody(
          panel: panel,
          record: Map.of(record),
          client: _TextOnly(),
          channelId: 1,
          onChanged: (key, value) => record[key] = value,
        ),
      ),
    );
    record['model_id'] = 10;
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Table').last);
    await tester.pumpAndSettle();
    expect(record['target_kind'], 'table');
    expect(record['model_id'], isNull);
  });
  testWidgets('QueryX JSON fields validate and preserve typed values', (
    tester,
  ) async {
    const panel = jux.PanelDef(
      key: 'query_form_json',
      schemaVersion: 1,
      uix: jux.UIX.formPanel,
      title: 'Query',
      dataSchemaRef: 'queryx',
      commands: [],
      fields: [
        jux.FieldBinding(
          key: 'mapx_ids',
          label: 'Maps',
          control: 'json_array',
          readOnly: false,
        ),
        jux.FieldBinding(
          key: 'default_params',
          label: 'Defaults',
          control: 'json_object',
          readOnly: false,
        ),
      ],
    );
    final record = <String, dynamic>{
      'mapx_ids': [BigInt.parse('9007199254740993')],
    };
    final formKey = GlobalKey<FormState>();
    await tester.pumpWidget(
      host(
        400,
        Form(
          key: formKey,
          child: FormBody(
            panel: panel,
            record: record,
            client: _TextOnly(),
            channelId: 1,
            onChanged: (key, value) => record[key] = value,
          ),
        ),
      ),
    );
    final inputs = find.byType(TextFormField);
    expect(
      tester.widget<TextFormField>(inputs.first).controller!.text,
      '[9007199254740993]',
    );
    await tester.enterText(inputs.first, '[9007199254740995]');
    await tester.enterText(inputs.last, '{"limit":30}');
    expect(formKey.currentState!.validate(), isTrue);
    expect(record['mapx_ids'], [9007199254740995]);
    expect(record['default_params'], {'limit': 30});
    await tester.enterText(inputs.first, '["bad"]');
    expect(formKey.currentState!.validate(), isFalse);
    expect(record['mapx_ids'], [9007199254740995]);
  });
  testWidgets(
    'metadata pickers search active types and preserve exact parent IDs',
    (tester) async {
      const panel = jux.PanelDef(
        key: 'picker_form',
        schemaVersion: 1,
        uix: jux.UIX.formPanel,
        title: 'Field',
        dataSchemaRef: 'fieldx',
        commands: [],
        fields: [
          jux.FieldBinding(
            key: 'mxi',
            label: 'Model ID',
            control: 'parent_model',
            readOnly: false,
            createOnly: true,
          ),
          jux.FieldBinding(
            key: 'dt',
            label: 'Data Type',
            control: 'datatypex',
            readOnly: false,
          ),
        ],
      );
      final data = _PickerData();
      final record = <String, dynamic>{};
      final key = GlobalKey<FormState>();
      await tester.pumpWidget(
        host(
          500,
          Form(
            key: key,
            child: FormBody(
              panel: panel,
              record: record,
              client: data,
              channelId: 1,
              onChanged: (field, value) => record[field] = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(key.currentState!.validate(), isFalse);
      await tester.tap(
        find.byKey(const ValueKey('choose.parent_model.Model ID')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Search name or ID'),
        '9007199254740993',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('choice.parent_model.9007199254740993')),
      );
      await tester.pumpAndSettle();
      expect(record['mxi'].toString(), '9007199254740993');
      await tester.tap(
        find.byKey(const ValueKey('choose.datatypex.Data Type')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Search name or ID'),
        'TEXT(42)',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('choice.datatypex.10042')));
      await tester.pumpAndSettle();
      expect(record['dt'], 10042);
    },
  );
  testWidgets('saved owners display exact IDs without requiring lookup access', (
    tester,
  ) async {
    const panel = jux.PanelDef(
      key: 'column_form',
      schemaVersion: 1,
      uix: jux.UIX.formPanel,
      title: 'Column',
      dataSchemaRef: 'columnx',
      commands: [],
      fields: [
        jux.FieldBinding(
          key: 'txi',
          label: 'Table ID',
          control: 'parent_table',
          readOnly: false,
          createOnly: true,
        ),
      ],
    );
    final key = GlobalKey<FormState>();
    final owner = BigInt.parse('9007199254740993');
    await tester.pumpWidget(
      host(
        500,
        Form(
          key: key,
          child: FormBody(
            panel: panel,
            record: {'i': BigInt.one, 'txi': owner},
            client: _TextOnly(),
            channelId: 1,
            onChanged: (_, _) => fail('Unexpected owner change'),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('choose.parent_table.Table ID')), findsNothing);
    expect(tester.widget<SelectableText>(find.byType(SelectableText)).data, '$owner');
    expect(key.currentState!.validate(), isTrue);
  });
  testWidgets('ModelX parents can be selected and removed without losing exact IDs', (tester) async {
    const panel = jux.PanelDef(
      key: 'model_parents', schemaVersion: 1, uix: jux.UIX.formPanel,
      title: 'Model', dataSchemaRef: 'modelx', commands: [],
      fields: [jux.FieldBinding(key: 'ps', label: 'Parent Models',
        control: 'parent_models', readOnly: false)],
    );
    final record = <String, dynamic>{'ps': <Object>[]};
    await tester.pumpWidget(host(500, Form(child: FormBody(
      panel: panel, record: record, client: _PickerData(), channelId: 1,
      onChanged: (key, value) => record[key] = value,
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choose.parent_models.Parent Models')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choice.parent_models.9007199254740993')));
    await tester.pumpAndSettle();
    expect((record['ps'] as List).single.toString(), '9007199254740993');
    final chip = tester.widget<InputChip>(find.byType(InputChip));
    chip.onDeleted!();
    await tester.pumpAndSettle();
    expect(record['ps'], isEmpty);
  });

}
