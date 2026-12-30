import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/data.dart' show Numeric;
import 'package:jcore/jux.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';

void main() {
  Finder key(String name) => find.byKey(ValueKey(name));
  final row = key('toolbar');
  final title = key('title-bar');
  const inline = ActionBarPlacement.inline;
  const hide = ActionBarPlacement.autoHide;

  Future<void> mount(
    WidgetTester t,
    double width, {
    ActionBarPlacement mode = inline,
    bool back = false,
    bool trailing = false,
    bool labels = false,
    double corner = 0,
    int span = 160,
    int count = 7,
    String heading = 'Title',
    double scale = 1,
    TextDirection direction = TextDirection.ltr,
    int identity = 1,
  }) async {
    const style = TextStyle(fontSize: 16, height: 1);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: 350,
              child: WorkspaceBars(
                bar: WorkspaceBar(span: Numeric.from(span)),
                capacity: 12,
                child: MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: Directionality(
                    textDirection: direction,
                    child: Builder(
                      builder: (context) => PanelFrame(
                        bars: (title: 50, toolbar: 50, font: 16),
                        config: PanelActionBarConfig(
                          placement: mode,
                          showLabels: labels,
                        ),
                        scrollIdentity: identity,
                        title: Text(
                          heading,
                          style: style,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        titleSize: PanelFrame.measure(context, heading, style),
                        titlePadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                        ),
                        corners: EdgeInsets.only(left: corner),
                        leading: back ? const BackButton() : null,
                        trailing: trailing
                            ? const Icon(Icons.open_in_full)
                            : null,
                        actionCount: count,
                        toolbar: ActionStrip(
                          panel: 'example',
                          showLabels: labels,
                          controls: [
                            for (var i = 0; i < count; i++)
                              (
                                label: 'Item $i',
                                button: IconButton(
                                  key: ValueKey('control-$i'),
                                  tooltip: 'Action $i',
                                  onPressed: () {},
                                  icon: const Icon(Icons.add),
                                ),
                              ),
                          ],
                        ),
                        body: Column(
                          children: [
                            Expanded(
                              child: ListView(
                                key: const ValueKey('records'),
                                children: const [
                                  TextField(key: ValueKey('draft')),
                                  SizedBox(height: 1500),
                                ],
                              ),
                            ),
                            const SizedBox(key: ValueKey('pager'), height: 48),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(t.getRect(key('pager')).bottom, 350);
  }

  testWidgets(
    'custom panels share placement and keep tabs outside the body scroll',
    (t) async {
      Future<void> render(ActionBarPlacement placement, double width) async {
        await t.pumpWidget(
          MaterialApp(
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: PanelScaffold(
                  title: 'Notes',
                  actionBar: PanelActionBarConfig(
                    placement: placement,
                    showLabels: true,
                  ),
                  leading: const BackButton(),
                  actions: [
                    IconButton(
                      tooltip: 'Pin',
                      icon: const Icon(Icons.push_pin),
                      onPressed: () {},
                    ),
                  ],
                  bottom: const PreferredSize(
                    preferredSize: Size.fromHeight(32),
                    child: Text('Tabs'),
                  ),
                  body: ListView(
                    key: const ValueKey('notes'),
                    children: const [SizedBox(height: 1200)],
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(
          t.getRect(find.byType(BackButton)).left,
          greaterThanOrEqualTo(50),
        );
        expect(
          t.getRect(key('notes')).top,
          t.getRect(find.text('Tabs')).bottom,
        );
      }

      await render(inline, 700);
      expect(row, findsNothing);
      expect(
        find.descendant(of: title, matching: find.byTooltip('Pin')),
        findsOneWidget,
      );
      await render(inline, 600); // 100 dp corners and 48 dp Back leave 452 dp.
      expect(find.text('Pin'), findsOneWidget);
      await render(ActionBarPlacement.defaultPlacement, 700);
      expect(row, findsOneWidget);
      await render(hide, 700);
      await t.drag(key('notes'), const Offset(0, -115));
      await t.pumpAndSettle();
      expect(row, findsNothing);
      expect(t.getRect(find.text('Tabs')).top, 50);
      await t.drag(key('notes'), const Offset(0, 65));
      await t.pumpAndSettle();
      expect(find.byTooltip('Pin').hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'inline measures usable Bars, Back, corners and actual controls',
    (t) async {
      for (final (width, back, corner, span, fits) in [
        (479, false, 0, 160, false),
        (480, false, 0, 160, true),
        (527, true, 0, 160, false),
        (528, true, 0, 160, true),
        (577, true, 50, 160, false),
        (578, true, 50, 160, true),
        (539, false, 0, 180, false),
        (540, false, 0, 180, true),
      ]) {
        await mount(
          t,
          width.toDouble(),
          back: back,
          corner: corner.toDouble(),
          span: span,
        );
        expect(row, fits ? findsNothing : findsOneWidget);
        expect(t.getRect(title).contains(t.getCenter(key('control-0'))), fits);
      }
      // In the test font a ten-letter heading occupies 160 dp.
      await mount(t, 480, heading: 'Inspection', count: 5, trailing: true);
      expect(row, findsNothing);
      expect(key('example-action-scroll'), findsNothing);
      await mount(t, 480, heading: 'Inspection', count: 6, trailing: true);
      expect(row, findsOneWidget);
      await mount(t, 524, heading: 'Inspection', count: 6, trailing: true);
      expect(row, findsNothing);
      expect(t.getSize(key('example-action-scroll')).width, 48);
      await mount(
        t,
        524,
        heading: 'Inspection',
        count: 6,
        trailing: true,
        scale: 2,
      );
      expect(row, findsOneWidget);
      await mount(
        t,
        700,
        heading: 'Inspection',
        count: 6,
        trailing: true,
        scale: 2,
      );
      expect(row, findsNothing);
    },
  );

  testWidgets('the default row stays visible and inline suppresses labels', (
    t,
  ) async {
    await mount(
      t,
      680,
      mode: ActionBarPlacement.defaultPlacement,
      labels: true,
    );
    expect(t.getRect(row).top, 50);
    expect(t.getSize(row).height, greaterThan(50));
    expect(find.text('Item 0'), findsOneWidget);
    expect(find.byTooltip('Action 0'), findsOneWidget);
    await t.drag(key('records'), const Offset(0, -140));
    await t.pumpAndSettle();
    expect(row, findsOneWidget);
    await mount(t, 680, labels: true);
    expect(find.text('Item 0'), findsNothing);
    expect(row, findsNothing);
    expect(t.getSize(key('control-0')), const Size.square(48));
    await mount(t, 375, labels: true);
    expect(find.text('Item 0'), findsOneWidget);
  });

  for (final direction in TextDirection.values) {
    testWidgets('autoHide follows only vertical body scroll in $direction', (
      t,
    ) async {
      Future<void> render([int id = 1]) =>
          mount(t, 288, mode: hide, direction: direction, identity: id);
      await render();
      final fixed = [for (var i = 0; i < 5; i++) t.getRect(key('control-$i'))];
      final extra = key('example-action-scroll');
      expect(t.getRect(extra).width, 48);
      final dx = direction == TextDirection.ltr ? -120.0 : 120.0;
      await t.drag(extra, Offset(dx, 0));
      await t.pumpAndSettle();
      expect(key('control-6').hitTestable(), findsOneWidget);
      expect([for (var i = 0; i < 5; i++) t.getRect(key('control-$i'))], fixed);
      expect(t.getRect(row).top, 50);
      await t.drag(key('records'), const Offset(0, -125));
      await t.pumpAndSettle();
      expect(row, findsNothing);
      expect(t.getRect(key('records')).top, 50);
      await render();
      expect(row, findsNothing);
      await t.drag(key('records'), const Offset(0, 50));
      await t.pumpAndSettle();
      expect(t.getRect(row).top, 50);
      expect(key('control-6').hitTestable(), findsOneWidget);
      await t.drag(key('records'), const Offset(0, -80));
      await t.pumpAndSettle();
      expect(row, findsNothing);
      await render(2);
      expect(row, findsOneWidget);
    });
  }

  testWidgets(
    'inline fallback keeps the draft, focus, caret and scroll position',
    (t) async {
      await mount(t, 620);
      await t.enterText(key('draft'), 'Unsaved');
      final input = t.widget<EditableText>(find.byType(EditableText));
      input.controller.selection = const TextSelection.collapsed(offset: 3);
      for (final width in [420.0, 620.0]) {
        await mount(t, width);
        final current = t.widget<EditableText>(find.byType(EditableText));
        expect(current.controller, same(input.controller));
        expect(current.controller.text, 'Unsaved');
        expect(current.controller.selection.baseOffset, 3);
        expect(current.focusNode.hasFocus, isTrue);
      }
      await t.drag(key('records'), const Offset(0, -170));
      await t.pumpAndSettle();
      final scrollable = find
          .descendant(of: key('records'), matching: find.byType(Scrollable))
          .first;
      double offset() => t.state<ScrollableState>(scrollable).position.pixels;
      final before = offset();
      expect(before, greaterThan(0));
      await mount(t, 375);
      await mount(t, 620);
      expect(offset(), before);
    },
  );
}
