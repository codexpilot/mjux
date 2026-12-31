import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart' as jux;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';

void main() {
  const longName = 'Long collection value that exceeds the visible column';
  final rows = [
    for (var i = 1; i <= 18; i++)
      <String, dynamic>{'i': i, 'n': i == 1 ? longName : 'Row $i', 'c': 'C$i'},
  ];
  final horizontal = find.byWidgetPredicate(
    (w) =>
        w is Scrollable &&
        axisDirectionToAxis(w.axisDirection) == Axis.horizontal,
  );

  Future<void> show(
    WidgetTester tester, {
    bool? scroll,
    bool pinned = true,
    int mode = jux.CollectionViewMode.table,
    ValueChanged<Object>? select,
  }) async {
    final panel = jux.PanelDef.fromJson({
      'key': 'orders',
      'schemaVersion': 3,
      'title': 'Orders',
      'uix': 10000,
      'dataSchemaRef': 'orders',
      'fields': [
        if (pinned) {'key': 'i', 'label': 'ID', 'control': 'display'},
        {'key': 'n', 'label': 'Order name', 'control': 'display'},
        {'key': 'c', 'label': 'Order code', 'control': 'display'},
      ],
      'commands': <Map<String, dynamic>>[],
      'collectionView': {
        'modes': [1, 2, 3, 4],
        'titleField': 'n',
        'supportingFields': ['c'],
        'tableHorizontalScroll': ?scroll,
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 260,
              height: 300,
              child: CollectionViewBody(
                panel: panel,
                rows: rows,
                selectedId: 1,
                onSelectRow: select ?? (_) {},
                registry: const RendererRegistry.defaults(),
                resolution: const jux.CollectionLayoutResolver().resolve(
                  visibleWidth: 260,
                  barSpan: 160,
                  allowedModes: panel.collectionView!.modes,
                  preference: mode,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Carousel scrolls one row of configured cards and emits typed selections',
    (tester) async {
      final selected = <Object>[];
      await show(
        tester,
        mode: jux.CollectionViewMode.carousel,
        select: selected.add,
      );
      expect(horizontal, findsOneWidget);
      expect(find.text(longName), findsOneWidget);
      expect(find.text('C1'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('carousel-previous')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Next items'));
      await tester.pumpAndSettle();
      final position = tester.state<ScrollableState>(horizontal).position;
      expect(position.pixels, greaterThan(0));
      await tester.tap(find.byKey(const ValueKey<Object>(2)));
      expect(selected, [2]);
      await tester.tap(find.byTooltip('Previous items'));
      await tester.pumpAndSettle();
      expect(position.pixels, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final pinned in [true, false]) {
    testWidgets(
      'fitted table retains every field and row action, pinned=$pinned',
      (tester) async {
        final selected = <Object>[];
        await show(tester, scroll: false, pinned: pinned, select: selected.add);
        expect(horizontal, findsNothing);
        expect(tester.getRect(find.byType(DataTable)).right, closeTo(260, .01));
        expect(
          find.byWidgetPredicate((w) => w is Tooltip && w.message == longName),
          findsOneWidget,
        );
        expect(
          tester.widget<Text>(find.text(longName)).overflow,
          TextOverflow.ellipsis,
        );
        expect(
          find.byIcon(Icons.check),
          pinned ? findsOneWidget : findsNothing,
        );
        final last = find.text('C2');
        final original = tester.getCenter(last);
        expect(original.dx, lessThan(260));
        await tester.drag(last, const Offset(-95, 0));
        await tester.pumpAndSettle();
        expect(tester.getCenter(last), original);
        await tester.tap(last);
        expect(selected, [2]);
        await tester.drag(last, const Offset(0, -125));
        await tester.pumpAndSettle();
        expect(tester.getCenter(last).dy, lessThan(original.dy));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('omitted and enabled allow overflow with the ID fixed', (
    tester,
  ) async {
    for (final scroll in [null, true]) {
      await show(tester, scroll: scroll);
      expect(horizontal, findsOneWidget);
      final id = tester.getCenter(find.text('ID'));
      final name = tester.getCenter(find.text('Order name'));
      // The horizontal viewport spans all rows. Drag inside the visible header.
      await tester.dragFrom(const Offset(180, 40), const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('ID')), id);
      expect(tester.getCenter(find.text('Order name')).dx, lessThan(name.dx));
      await show(tester, scroll: false);
      expect(horizontal, findsNothing);
      expect(
        tester.getRect(find.text('Order code')).right,
        lessThanOrEqualTo(260),
      );
    }
  });

  testWidgets('disabling table scroll leaves forced Grid overflow available', (
    tester,
  ) async {
    await show(tester, scroll: false, mode: jux.CollectionViewMode.grid);
    expect(horizontal, findsOneWidget);
    expect(
      tester.state<ScrollableState>(horizontal).position.maxScrollExtent,
      60,
    );
  });

  testWidgets('TableX collection cards show all four summary fields', (
    tester,
  ) async {
    final panel = jux.PanelDef.fromJson({
      'key': 'tablex_collection',
      'schemaVersion': 3,
      'title': 'Tables',
      'uix': 10000,
      'dataSchemaRef': 'tablex',
      'fields': [
        {'key': 'i', 'label': 'ID', 'control': 'display'},
        {'key': 'n', 'label': 'Name', 'control': 'display'},
        {'key': 'c', 'label': 'Code', 'control': 'display'},
        {'key': 'ttx', 'label': 'Type', 'control': 'display'},
      ],
      'commands': <Map<String, dynamic>>[],
      'collectionView': {
        'modes': [1, 2, 3],
        'titleField': 'n',
        'supportingFields': ['c'],
      },
    });
    final selected = <Object>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 180,
            child: CollectionViewBody(
              panel: panel,
              rows: const [
                {'i': 1, 'n': 'Customer', 'c': 't_customer', 'ttx': 100010},
              ],
              rowSummaries: const {
                1: CollectionRowSummary(
                  topTrailing: '5 columns',
                  topSemantics: '5 columns',
                  bottomTrailing: 'BIGINT',
                  bottomSemantics: 'BIGINT',
                ),
              },
              selectedId: 1,
              onSelectRow: selected.add,
              registry: const RendererRegistry.defaults(),
              resolution: const jux.CollectionLayoutResolver().resolve(
                visibleWidth: 420,
                barSpan: 160,
                allowedModes: [1, 2, 3],
                preference: 1,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Customer'), findsOneWidget);
    expect(find.text('5 columns'), findsOneWidget);
    expect(find.text('t_customer'), findsOneWidget);
    expect(find.text('BIGINT'), findsOneWidget);
    final trailing = tester.getTopRight(find.byType(Card)).dx - 12;
    for (final value in ['5 columns', 'BIGINT']) {
      expect(tester.getTopRight(find.text(value)).dx, closeTo(trailing, 0.1));
    }
    final card = tester.widget<Card>(find.byType(Card));
    expect(card.shape, isA<RoundedRectangleBorder>());
    expect((card.shape! as RoundedRectangleBorder).side.width, 2);
    await tester.tap(find.text('Customer'));
    expect(selected, [1]);
    expect(tester.takeException(), isNull);
  });
}
