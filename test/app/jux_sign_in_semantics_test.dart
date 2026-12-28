import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart';
import 'package:jcore/metax.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget app({List<MessagePack> runtimePacks = const []}) {
    return JuxLocalizationScope(
      appKey: 'contextstudio',
      runtimePacks: runtimePacks,
      child: MaterialApp(
        home: JuxApp(
          appId: 'contextstudio',
          title: 'ContextStudio',
          gateway: ApiGateway(
            baseUri: Uri.parse('http://localhost:5010'),
            transport: (method, uri, headers, body) => throw StateError(
              'The sign-in screen should not send a request before submission.',
            ),
          ),
          editableServer: true,
          physicalKeyboard: const Stream<bool>.empty(),
        ),
      ),
    );
  }

  Future<void> mount(
    WidgetTester tester, {
    List<MessagePack> runtimePacks = const [],
  }) async {
    await tester.pumpWidget(app(runtimePacks: runtimePacks));
    await tester.pumpAndSettle();
  }

  testWidgets('every editable sign-in field has its own accessible name', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await mount(tester);
      expect(find.byIcon(Icons.dataset), findsOneWidget);
      final labels = ['Server URL', 'Username', 'Password'];
      final nodes = <SemanticsNode>[];
      for (final (index, label) in labels.indexed) {
        final found = find.semantics
            .byPredicate(
              (node) =>
                  node.label == label &&
                  node.getSemanticsData().flagsCollection.isTextField,
            )
            .evaluate();
        expect(found, hasLength(1), reason: '$label field nodes');
        final semanticsNode = found.single;
        nodes.add(semanticsNode);
        expect(semanticsNode.label, label);
        final data = semanticsNode.getSemanticsData();
        expect(data.flagsCollection.isTextField, isTrue);
        expect(data.flagsCollection.isObscured, label == 'Password');
        expect(data.value, ['http://localhost:5010', '', ''][index]);
      }
      // The field labels identify the inputs; the server value is not a name.
      expect(
        tester
            .widgetList<EditableText>(find.byType(EditableText))
            .map((e) => e.controller.text),
        ['http://localhost:5010', '', ''],
      );
      expect(nodes.toSet(), hasLength(3));
      expect(
        find.semantics
            .byPredicate(
              (node) => node.getSemanticsData().flagsCollection.isTextField,
            )
            .evaluate(),
        containsAll(nodes),
      );
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('shared messages override names in the sign-in form', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final l10n = MessagePack.fromJson(
        jsonDecode(
          jsonEncode(<String, Object>{
            'locale': 'en',
            'messages': <String, String>{
              'auth.server': 'Hub address',
              'auth.username': 'Account',
              'auth.password': 'Secret',
            },
          }),
        ) as Map<String, dynamic>,
      );
      await mount(tester, runtimePacks: [l10n]);
      await tester.pumpAndSettle();
      expect(find.text('Hub address'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Secret'), findsOneWidget);
      final found = find.semantics
          .byPredicate(
            (node) =>
                node.label == 'Hub address' &&
                node.getSemanticsData().flagsCollection.isTextField,
          )
          .evaluate();
      expect(found, hasLength(1));
      expect(found.single.value, 'http://localhost:5010');
      await tester.pumpWidget(const SizedBox.shrink());
    } finally {
      semantics.dispose();
    }
  });
}
